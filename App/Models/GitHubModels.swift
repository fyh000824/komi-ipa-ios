import Foundation

// MARK: - GitHub REST 响应模型（对齐安卓版 DTO，snake_case 映射）

/// 仓库所有者
struct GitHubOwner: Codable, Identifiable, Equatable, Hashable {
    let id: Int
    let login: String
    let avatarUrl: String
    let htmlUrl: String

    enum CodingKeys: String, CodingKey {
        case id, login
        case avatarUrl = "avatar_url"
        case htmlUrl = "html_url"
    }
}

/// 搜索结果中的仓库条目
struct GitHubRepo: Codable, Identifiable, Equatable, Hashable {
    let id: Int
    let name: String
    let fullName: String
    let owner: GitHubOwner
    let description: String?
    let defaultBranch: String
    let htmlUrl: String
    let stargazersCount: Int
    let forksCount: Int
    let language: String?
    let topics: [String]?
    let updatedAt: String
    let isFork: Bool
    /// 详情页展示用（搜索接口一并返回，缺失时为 nil，不额外发请求）
    let license: GitHubLicense?
    let pushedAt: String?
    let homepage: String?

    enum CodingKeys: String, CodingKey {
        case id, name, description, owner, language, topics
        case fullName = "full_name"
        case defaultBranch = "default_branch"
        case htmlUrl = "html_url"
        case stargazersCount = "stargazers_count"
        case forksCount = "forks_count"
        case updatedAt = "updated_at"
        case isFork = "fork"
        case license, homepage
        case pushedAt = "pushed_at"
    }
}

/// 仓库许可证
struct GitHubLicense: Codable, Equatable, Hashable {
    let key: String?
    let name: String?
    let spdxId: String?

    enum CodingKeys: String, CodingKey {
        case key, name
        case spdxId = "spdx_id"
    }

    /// 优先显示 SPDX 短名（如 MIT），NOASSERTION 时退回全名
    var displayName: String? {
        if let spdxId, !spdxId.isEmpty, spdxId != "NOASSERTION" { return spdxId }
        if let name, !name.isEmpty { return name }
        return nil
    }
}

/// /search/repositories 响应
struct GitHubRepoSearchResponse: Codable {
    let totalCount: Int
    let items: [GitHubRepo]

    enum CodingKeys: String, CodingKey {
        case items
        case totalCount = "total_count"
    }
}

/// Release 资产（.ipa 文件）
struct GitHubAsset: Codable, Equatable, Identifiable {
    let id: Int
    let name: String
    let size: Int64
    let downloadUrl: String

    enum CodingKeys: String, CodingKey {
        case id, name, size
        case downloadUrl = "browser_download_url"
    }
}

/// Release 条目
struct GitHubRelease: Codable, Equatable, Identifiable {
    let id: Int
    let tagName: String
    let name: String?
    let body: String?
    let htmlUrl: String?
    let draft: Bool?
    let prerelease: Bool?
    let publishedAt: String?
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case id, name, body, draft, prerelease, assets
        case tagName = "tag_name"
        case htmlUrl = "html_url"
        case publishedAt = "published_at"
    }

    /// 标题：优先 Release 名称，空时用 tag
    var displayTitle: String {
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty { return name }
        return tagName
    }
}

/// Git 树条目
struct TreeEntry: Codable, Equatable {
    let path: String
    let type: String
    let size: Int64?
}

/// /git/trees/{branch}?recursive=1 响应
struct GitTreeResponse: Codable {
    let tree: [TreeEntry]
}
