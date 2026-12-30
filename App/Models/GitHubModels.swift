import Foundation

// MARK: - GitHub REST 响应模型（对齐安卓版 DTO，snake_case 映射）

/// 仓库所有者
struct GitHubOwner: Codable, Identifiable, Equatable {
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
struct GitHubRepo: Codable, Identifiable, Equatable {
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

    enum CodingKeys: String, CodingKey {
        case id, name, description, owner, language, topics
        case fullName = "full_name"
        case defaultBranch = "default_branch"
        case htmlUrl = "html_url"
        case stargazersCount = "stargazers_count"
        case forksCount = "forks_count"
        case updatedAt = "updated_at"
        case isFork = "fork"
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
struct GitHubAsset: Codable, Equatable {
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
struct GitHubRelease: Codable, Equatable {
    let id: Int
    let tagName: String
    let draft: Bool?
    let publishedAt: String?
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case id, draft, assets
        case tagName = "tag_name"
        case publishedAt = "published_at"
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
