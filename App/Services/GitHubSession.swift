import Foundation
import Combine

/// GitHub 可选凭证。
/// 检索公开仓库无需登录；保存 Token 仅用于把访问限流从匿名 60 次/小时提高到 5000 次/小时。
@MainActor
final class GitHubSession: ObservableObject {
    static let shared = GitHubSession()

    private let tokenKey = "github_token"
    private let userLoginKey = "github_user_login"
    private let clientIdKey = "github_oauth_client_id"

    @Published private(set) var token: String?
    @Published private(set) var login: String?
    @Published private(set) var clientId: String?

    /// 是否已配置可选 Token（不强制登录，仅表示本地存了凭证）
    var hasToken: Bool {
        guard let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return true
    }

    private init() {
        token = UserDefaults.standard.string(forKey: tokenKey)
        login = UserDefaults.standard.string(forKey: userLoginKey)
        clientId = UserDefaults.standard.string(forKey: clientIdKey)
    }

    /// 保存凭证（粘贴 PAT 或其他方式换取的 access_token）
    func signIn(token: String, login: String? = nil) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        self.token = trimmed
        self.login = login
        UserDefaults.standard.set(trimmed, forKey: tokenKey)
        UserDefaults.standard.set(login, forKey: userLoginKey)
    }

    /// 保存 OAuth App Client ID（设备码授权用；属于应用配置，退出登录时不清掉）
    func setClientId(_ id: String) {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        clientId = trimmed.isEmpty ? nil : trimmed
        UserDefaults.standard.set(trimmed.isEmpty ? nil : trimmed, forKey: clientIdKey)
    }

    func signOut() {
        token = nil
        login = nil
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: userLoginKey)
    }
}
