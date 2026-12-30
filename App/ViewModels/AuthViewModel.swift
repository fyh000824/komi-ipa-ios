import Foundation
import Combine

@MainActor
final class AuthViewModel: ObservableObject {
    let session: GitHubSession
    private let api = GitHubAPI.shared
    private var cancellables = Set<AnyCancellable>()

    @Published var inputToken = ""
    @Published var isVerifying = false
    @Published var errorMessage: String?

    var hasToken: Bool { session.hasToken }
    var currentLogin: String? { session.login }

    init(session: GitHubSession? = nil) {
        self.session = session ?? .shared
        // 会话状态变化时转发，让观察本 ViewModel 的界面同步刷新
        session.$token
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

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
            let login = try await api.fetchUserLogin()
            session.signIn(token: token, login: login)
            inputToken = ""
            errorMessage = nil
        } catch {
            errorMessage = (error as? GitHubError)?.errorDescription ?? error.localizedDescription
        }
        isVerifying = false
    }

    func signOut() {
        session.signOut()
        inputToken = ""
        errorMessage = nil
    }
}
