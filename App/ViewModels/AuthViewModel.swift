import Foundation
import Combine

@MainActor
final class AuthViewModel: ObservableObject {
    let session: GitHubSession
    private let api = GitHubAPI.shared
    private let deviceFlow = DeviceFlowService.shared
    private var cancellables = Set<AnyCancellable>()
    private var deviceTask: Task<Void, Never>?

    @Published var inputToken = ""
    @Published var isVerifying = false
    @Published var errorMessage: String?

    // MARK: 设备码授权状态
    @Published var clientIdInput = ""
    @Published var deviceInfo: DeviceCodeInfo?
    @Published var deviceBusy = false
    @Published var deviceMessage: String?

    var hasToken: Bool { session.hasToken }
    var currentLogin: String? { session.login }

    init(session: GitHubSession? = nil) {
        self.session = session ?? .shared
        clientIdInput = self.session.clientId ?? ""
        // 会话状态变化时转发，让观察本 ViewModel 的界面同步刷新
        self.session.$token
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    private var resolvedClientId: String {
        let input = clientIdInput.trimmingCharacters(in: .whitespacesAndNewlines)
        return input.isEmpty ? (session.clientId ?? "") : input
    }

    // MARK: - 方式一：粘贴 Token

    /// 校验并保存可选 Token（PAT）。登录不是使用前提，仅用于提高限流。
    func signIn() async {
        let token = inputToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            errorMessage = "请先粘贴 GitHub Token"
            return
        }
        isVerifying = true
        errorMessage = nil
        do {
            let login = try await api.fetchUserLogin(token: token)
            session.signIn(token: token, login: login)
            inputToken = ""
            errorMessage = nil
        } catch {
            errorMessage = (error as? GitHubError)?.errorDescription ?? error.localizedDescription
        }
        isVerifying = false
    }

    // MARK: - 方式二：设备码授权

    func startDeviceFlow() {
        let cid = resolvedClientId
        guard !cid.isEmpty else {
            deviceMessage = DeviceFlowError.noClientId.errorDescription
            return
        }
        deviceTask?.cancel()
        deviceBusy = true
        deviceMessage = nil
        deviceInfo = nil
        session.setClientId(cid)
        deviceTask = Task { await runDeviceFlow(clientId: cid) }
    }

    private func runDeviceFlow(clientId: String) async {
        do {
            let info = try await deviceFlow.requestDeviceCode(clientId: clientId)
            if Task.isCancelled { return }
            deviceInfo = info

            var interval = info.interval
            let deadline = Date().addingTimeInterval(TimeInterval(info.expiresIn))

            while Date() < deadline {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: UInt64(max(interval, 1)) * 1_000_000_000)
                if Task.isCancelled { return }

                let poll = try await deviceFlow.pollAccessToken(clientId: clientId, deviceCode: info.deviceCode)
                switch poll {
                case .approved(let token):
                    session.signIn(token: token, login: nil)
                    let login = try? await api.fetchUserLogin()
                    if let login { session.signIn(token: token, login: login) }
                    deviceBusy = false
                    deviceInfo = nil
                    deviceMessage = nil
                    return
                case .pending:
                    break
                case .slowDown:
                    interval += 5
                }
            }
            throw DeviceFlowError.expired
        } catch {
            guard !Task.isCancelled else { return }
            deviceMessage = (error as? DeviceFlowError)?.errorDescription ?? error.localizedDescription
            deviceBusy = false
            deviceInfo = nil
        }
    }

    func cancelDeviceFlow() {
        deviceTask?.cancel()
        deviceTask = nil
        deviceBusy = false
        deviceInfo = nil
    }

    // MARK: - 退出

    func signOut() {
        cancelDeviceFlow()
        session.signOut()
        inputToken = ""
        errorMessage = nil
        deviceMessage = nil
    }
}
