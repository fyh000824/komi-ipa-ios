import Foundation

/// GitHub 调用错误
enum GitHubError: LocalizedError, Equatable {
    case rateLimit
    case unauthorized
    case http(Int, String)
    case decoding
    case network(String)

    var errorDescription: String? {
        switch self {
        case .rateLimit:
            return "GitHub 调用次数已达限流，请稍后再试或登录后使用。"
        case .unauthorized:
            return "登录凭证已失效，请重新登录。"
        case .http(let code, let body):
            return "请求失败（HTTP \(code)）：\(body)"
        case .decoding:
            return "返回数据解析失败。"
        case .network(let msg):
            return "网络错误：\(msg)"
        }
    }
}

/// GitHub REST API 封装（URLSession + async/await）
final class GitHubAPI: Sendable {
    static let shared = GitHubAPI()

    private let base = "https://api.github.com"
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        config.httpMaximumConnectionsPerHost = 6
        session = URLSession(configuration: config)
    }

    // MARK: - 公开接口

    /// 搜索仓库
    func fetchRepos(query: String, sort: String, page: Int) async throws -> GitHubRepoSearchResponse {
        var components = URLComponents(string: base + "/search/repositories")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "sort", value: sort),
            URLQueryItem(name: "order", value: "desc"),
            URLQueryItem(name: "per_page", value: "30"),
            URLQueryItem(name: "page", value: "\(page)"),
        ]
        return try await get(url: components.url!, response: GitHubRepoSearchResponse.self)
    }

    /// 仓库 Releases（取前 10 条）
    func fetchReleases(owner: String, repo: String) async throws -> [GitHubRelease] {
        let url = URL(string: base + "/repos/\(owner)/\(repo)/releases?per_page=10")!
        return try await get(url: url, response: [GitHubRelease].self)
    }

    /// 仓库 Git 树（递归）
    func fetchTree(owner: String, repo: String, branch: String) async throws -> GitTreeResponse {
        let encodedBranch = branch.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? branch
        let url = URL(string: base + "/repos/\(owner)/\(repo)/git/trees/\(encodedBranch)?recursive=1")!
        return try await get(url: url, response: GitTreeResponse.self)
    }

    /// README 原文（markdown），拿不到返回 nil
    func fetchReadme(owner: String, repo: String) async throws -> String? {
        let url = URL(string: base + "/repos/\(owner)/\(repo)/readme")!
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
        let (data, http) = try await authorizedData(request: request)
        if http.statusCode == 404 { return nil }
        guard (200...299).contains(http.statusCode) else { throw Self.mapError(http, data: data) }
        return String(data: data, encoding: .utf8)
    }

    /// 校验 token 并返回登录用户名；失败抛错。
    /// 传入 token 时用它校验（粘贴 PAT 保存前校验，此时本地还没存）；
    /// 不传时用本地已保存的凭证。
    func fetchUserLogin(token: String? = nil) async throws -> String {
        let url = URL(string: base + "/user")!
        var request = URLRequest(url: url)
        if let token, !token.isEmpty {
            request.setValue("token \(token)", forHTTPHeaderField: "Authorization")
        }
        let (data, http): (Data, HTTPURLResponse)
        do {
            (data, http) = try await authorized(request: request)
        } catch {
            throw GitHubError.network(error.localizedDescription)
        }
        guard (200...299).contains(http.statusCode) else { throw Self.mapError(http, data: data) }
        do {
            let user = try JSONDecoder().decode(GitHubOwner.self, from: data)
            return user.login
        } catch {
            throw GitHubError.decoding
        }
    }

    // MARK: - 内部

    private func get<T: Decodable>(url: URL, response: T.Type) async throws -> T {
        let request = URLRequest(url: url)
        let (data, http): (Data, HTTPURLResponse)
        do {
            (data, http) = try await authorized(request: request)
        } catch {
            throw GitHubError.network(error.localizedDescription)
        }
        guard (200...299).contains(http.statusCode) else { throw Self.mapError(http, data: data) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw GitHubError.decoding
        }
    }

    private func authorizedData(request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await authorized(request: request)
    }

    private func authorized(request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var request = request
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("KomiIpa/1.0", forHTTPHeaderField: "User-Agent")
        if request.value(forHTTPHeaderField: "Authorization") == nil,
           let token = await GitHubSession.shared.token, !token.isEmpty {
            request.setValue("token \(token)", forHTTPHeaderField: "Authorization")
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw GitHubError.network("无效响应")
            }
            if http.statusCode == 401, await GitHubSession.shared.hasToken {
                // Token 已失效：清掉本地凭证，回到匿名访问，不再反复 401
                Task { await GitHubSession.shared.signOut() }
            }
            if http.statusCode == 403 || http.statusCode == 429 {
                let remaining = http.value(forHTTPHeaderField: "X-RateLimit-Remaining") ?? "0"
                if remaining == "0" { throw GitHubError.rateLimit }
            }
            return (data, http)
        } catch let error as GitHubError {
            throw error
        } catch {
            throw GitHubError.network(error.localizedDescription)
        }
    }

    private static func mapError(_ http: HTTPURLResponse, data: Data) -> GitHubError {
        if http.statusCode == 401 || http.statusCode == 403 {
            let remaining = http.value(forHTTPHeaderField: "X-RateLimit-Remaining") ?? "0"
            if remaining == "0" { return .rateLimit }
            return .unauthorized
        }
        let body = String(data: data, encoding: .utf8) ?? ""
        return .http(http.statusCode, String(body.prefix(200)))
    }
}
