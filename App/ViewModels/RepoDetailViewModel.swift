import Foundation
import Combine

/// 项目详情页状态：README 与 Releases 按需并行加载，各自独立成败，
/// 一边失败不挡另一边；只在进入详情页时各发一次请求，省匿名限流。
@MainActor
final class RepoDetailViewModel: ObservableObject {
    let repo: GitHubRepo

    @Published private(set) var readme: String?
    @Published private(set) var readmeLoaded = false
    @Published private(set) var readmeError: String?

    @Published private(set) var releases: [GitHubRelease] = []
    @Published private(set) var releasesLoaded = false
    @Published private(set) var releasesError: String?

    private let api = GitHubAPI.shared
    private var started = false

    init(repo: GitHubRepo) {
        self.repo = repo
    }

    var isLoading: Bool { !readmeLoaded || !releasesLoaded }

    /// 进入详情页时调用；重复调用（视图重现）不重复发请求。
    func loadIfNeeded() async {
        guard !started else { return }
        started = true
        await load()
    }

    /// 失败后手动重试：只重拉没成功的那部分。
    func retry() async {
        if readmeError != nil { readmeLoaded = false; readmeError = nil }
        if releasesError != nil { releasesLoaded = false; releasesError = nil }
        await load()
    }

    private func load() async {
        let owner = repo.owner.login
        let name = repo.name
        // README 与 Releases 并行请求，互不阻塞
        async let readmeTask = fetchReadme(owner: owner, repo: name)
        async let releasesTask = fetchReleases(owner: owner, repo: name)
        let (readmeResult, releasesResult) = await (readmeTask, releasesTask)

        if !readmeLoaded {
            switch readmeResult {
            case .success(let text):
                readme = text
                readmeError = nil
            case .failure(let message):
                readmeError = message
            }
            readmeLoaded = true
        }
        if !releasesLoaded {
            switch releasesResult {
            case .success(let list):
                // 草稿不展示；按发布时间倒序（接口默认即倒序，这里兜底排序）
                releases = list
                    .filter { $0.draft != true }
                    .sorted { ($0.publishedAt ?? "") > ($1.publishedAt ?? "") }
                releasesError = nil
            case .failure(let message):
                releasesError = message
            }
            releasesLoaded = true
        }
    }

    private enum FetchResult<T> {
        case success(T)
        case failure(String)
    }

    private func fetchReadme(owner: String, repo: String) async -> FetchResult<String?> {
        if readmeLoaded && readmeError == nil { return .success(readme) }
        do {
            return .success(try await api.fetchReadme(owner: owner, repo: repo))
        } catch {
            return .failure(Self.message(from: error))
        }
    }

    private func fetchReleases(owner: String, repo: String) async -> FetchResult<[GitHubRelease]> {
        if releasesLoaded && releasesError == nil { return .success(releases) }
        do {
            return .success(try await api.fetchReleases(owner: owner, repo: repo))
        } catch {
            return .failure(Self.message(from: error))
        }
    }

    private static func message(from error: Error) -> String {
        (error as? GitHubError)?.errorDescription ?? error.localizedDescription
    }
}
