import Foundation
import Combine

@MainActor
final class AuthViewModel: ObservableObject {
    let session: GitHubSession
    private let api = GitHubAPI.shared

    @Published var inputToken = ""
    @Published var isVerifying = false
    @Published var errorMessage: String?

    var isSignedIn: Bool { session.isSignedIn }
    var currentLogin: String? { session.login }

    init(session: GitHubSession? = nil) {
        self.session = session ?? .shared
    }

    /// 校验并保存 token（PAT）。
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
