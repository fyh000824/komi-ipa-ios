import Foundation
import Combine

/// 候选 IPA 弹层状态
struct CandidatesSheet: Equatable {
    let repo: GitHubRepo
    var candidates: [IpaCandidate]
    var isLoading: Bool
    var errorMessage: String?
}

@MainActor
final class IpaViewModel: ObservableObject {
    @Published var query = ""
    @Published var sort: IpaSort = .popular

    @Published private(set) var activeQuery = ""
    @Published private(set) var items: [IpaRepoItem] = []
    @Published private(set) var hasMore = false
    @Published private(set) var isLoading = false
    @Published private(set) var isRefreshing = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage: String?
    @Published var sheet: CandidatesSheet?

    private var nextPage: Int? = nil
    private let collector = IpaCollector.shared
    private let api = GitHubAPI.shared

    // MARK: - 动作

    func submitSearch() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q != activeQuery else { return }
        activeQuery = q
        resetAndLoad()
    }

    func clearQuery() {
        query = ""
        guard !activeQuery.isEmpty else { return }
        activeQuery = ""
        resetAndLoad()
    }

    func selectSort(_ sort: IpaSort) {
        guard sort != self.sort else { return }
        self.sort = sort
        resetAndLoad()
    }

    func refresh() async {
        await loadPage(1, replace: true, isRefresh: true)
    }

    func retry() async {
        await loadPage(1, replace: true, isRefresh: false)
    }

    func loadMore() async {
        guard let np = nextPage, !isLoading, !isRefreshing, !isLoadingMore else { return }
        isLoadingMore = true
        await loadPage(np, replace: false, isRefresh: false)
    }

    func openCandidates(_ repo: GitHubRepo) async {
        sheet = CandidatesSheet(repo: repo, candidates: [], isLoading: true, errorMessage: nil)
        do {
            let candidates = try await collector.collectCandidates(
                owner: repo.owner.login,
                repo: repo.name,
                branch: repo.defaultBranch,
                includeSecondary: true
            )
            guard sheet?.repo.id == repo.id else { return }
            sheet = CandidatesSheet(
                repo: repo,
                candidates: candidates,
                isLoading: false,
                errorMessage: candidates.isEmpty ? "未在该仓库找到可下载的 IPA" : nil
            )
        } catch {
            guard sheet?.repo.id == repo.id else { return }
            sheet = CandidatesSheet(
                repo: repo,
                candidates: [],
                isLoading: false,
                errorMessage: Self.message(from: error)
            )
        }
    }

    func retryCandidates() async {
        guard let repo = sheet?.repo else { return }
        await openCandidates(repo)
    }

    func dismissCandidates() {
        sheet = nil
    }

    // MARK: - 内部

    private func resetAndLoad() {
        items = []
        nextPage = nil
        hasMore = false
        Task { await loadPage(1, replace: true, isRefresh: false) }
    }

    private func loadPage(_ target: Int, replace: Bool, isRefresh: Bool) async {
        if replace {
            isLoading = items.isEmpty && !isRefresh
            isRefreshing = isRefresh
            errorMessage = nil
        }
        do {
            let response = try await api.fetchRepos(
                query: buildSearchQuery(),
                sort: sort.githubSort,
                page: target
            )
            let probed = await probeRepos(response.items)

            let merged: [IpaRepoItem]
            if replace {
                merged = probed
            } else {
                let existing = Set(items.map { $0.id })
                merged = items + probed.filter { !existing.contains($0.id) }
            }
            items = merged
            nextPage = response.items.count == 30 ? target + 1 : nil
            hasMore = nextPage != nil
            isLoading = false
            isRefreshing = false
            isLoadingMore = false
        } catch {
            if items.isEmpty { errorMessage = Self.message(from: error) }
            isLoading = false
            isRefreshing = false
            isLoadingMore = false
        }
    }

    /// 分批并发探测仓库（每批 6 个）
    private func probeRepos(_ repos: [GitHubRepo]) async -> [IpaRepoItem] {
        var out: [IpaRepoItem] = []
        let batchSize = 6
        for start in stride(from: 0, to: repos.count, by: batchSize) {
            let end = min(start + batchSize, repos.count)
            let slice = repos[start..<end]
            await withTaskGroup(of: IpaRepoItem?.self) { group in
                for repo in slice {
                    group.addTask { await self.collector.probeRepo(repo) }
                }
                while let result = await group.next() {
                    if let result { out.append(result) }
                }
            }
        }
        return out
    }

    private func buildSearchQuery() -> String {
        let clean = activeQuery
            .replacingOccurrences(of: "\"", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let term = clean.isEmpty ? "ipa" : "\"\(clean)\""
        return "\(term) archived:false fork:true"
    }

    private static func message(from error: Error) -> String {
        (error as? GitHubError)?.errorDescription ?? error.localizedDescription
    }
}
