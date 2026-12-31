import Foundation

/// IPA 候选来源
enum IpaSource: String, Codable, Equatable, Hashable, CaseIterable {
    case release
    case sourceTree
    case readme

    var label: String {
        switch self {
        case .release: return "Release"
        case .sourceTree: return "源码"
        case .readme: return "README"
        }
    }
}

/// 榜单排序
enum IpaSort: String, Codable, Equatable, CaseIterable {
    case popular
    case recentlyUpdated
    case newest

    var label: String {
        switch self {
        case .popular: return "热门"
        case .recentlyUpdated: return "最近更新"
        case .newest: return "最新发布"
        }
    }

    /// GitHub search API 的 sort 参数
    var githubSort: String {
        switch self {
        case .popular: return "stars"
        case .recentlyUpdated: return "updated"
        case .newest: return "releases"
        }
    }
}

/// 一个可下载的 .ipa 候选
struct IpaCandidate: Identifiable, Equatable {
    let source: IpaSource
    let fileName: String
    let downloadUrl: String
    let version: String?
    let sizeBytes: Int64?
    let publishedAt: String?

    var id: String { downloadUrl }
}

/// 列表里的仓库 + 它包含的 IPA 来源
struct IpaRepoItem: Identifiable, Equatable, Hashable {
    let repo: GitHubRepo
    let sources: [IpaSource]

    var id: Int { repo.id }
}
