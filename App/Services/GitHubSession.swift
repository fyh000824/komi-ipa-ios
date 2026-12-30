import Foundation
import Combine

/// GitHub 登录态与凭证存储。
/// 起步用 UserDefaults；正式版可替换为 Keychain。
@MainActor
final class GitHubSession: ObservableObject {
    static let shared = GitHubSession()

    private let tokenKey = "github_token"
    private let userLoginKey = "github_user_login"

    @Published private(set) var token: String?
    @Published private(set) var login: String?

    var isSignedIn: Bool {
        guard let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return true
    }

    private init() {
        token = UserDefaults.standard.string(forKey: tokenKey)
        login = UserDefaults.standard.string(forKey: userLoginKey)
    }

    /// 保存凭证（粘贴 PAT 或 Device Flow 换取的 access_token）
    func signIn(token: String, login: String? = nil) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        self.token = trimmed
        self.login = login
        UserDefaults.standard.set(trimmed, forKey: tokenKey)
        UserDefaults.standard.set(login, forKey: userLoginKey)
    }

    func signOut() {
        token = nil
        login = nil
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: userLoginKey)
    }
}
