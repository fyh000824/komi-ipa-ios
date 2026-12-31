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
    /// 搜索框文本：停顿 500ms 自动搜索（回车立即搜）
    @Published var query = "" {
        didSet { scheduleDebouncedSearch() }
    }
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
    /// 「关键词 + ipa」无结果时退回纯关键词查询，分页沿用同一口径
    private var usingFallbackQuery = false
    /// 递增代号：旧请求晚返回时丢弃，避免覆盖新搜索结果
    private var loadGeneration = 0
    private var debounceTask: Task<Void, Never>?
    private var suppressDebounce = false
    private let collector = IpaCollector.shared
    private let api = GitHubAPI.shared

    private var isSearching: Bool { !activeQuery.isEmpty }

    // MARK: - 动作

    func submitSearch() {
        debounceTask?.cancel()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q != activeQuery else { return }
        activeQuery = q
        resetAndLoad()
    }

    func clearQuery() {
        debounceTask?.cancel()
        suppressDebounce = true
        query = ""
        suppressDebounce = false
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
        await loadPage(1, replace: true, isRefresh: true, generation: loadGeneration)
    }

    func retry() async {
        await loadPage(1, replace: true, isRefresh: false, generation: loadGeneration)
    }

    func loadMore() async {
        guard let np = nextPage, !isLoading, !isRefreshing, !isLoadingMore else { return }
        isLoadingMore = true
        await loadPage(np, replace: false, isRefresh: false, generation: loadGeneration)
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

    private func scheduleDebouncedSearch() {
        guard !suppressDebounce else { return }
        debounceTask?.cancel()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q != activeQuery else { return }
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            self?.submitSearch()
        }
    }

    private func resetAndLoad() {
        items = []
        nextPage = nil
        hasMore = false
        usingFallbackQuery = false
        isLoading = true
        errorMessage = nil
        loadGeneration += 1
        let generation = loadGeneration
        Task { await loadPage(1, replace: true, isRefresh: false, generation: generation) }
    }

    private func loadPage(_ target: Int, replace: Bool, isRefresh: Bool, generation: Int) async {
        if replace {
            isLoading = items.isEmpty && !isRefresh
            isRefreshing = isRefresh
            errorMessage = nil
        }
        do {
            var page = target
            var probed: [IpaRepoItem] = []
            var lastResponseCount = 0
            // 榜单模式逐个探测 IPA：整页都被过滤时自动翻下一页（最多多翻 2 页），
            // 避免「有结果却显示空列表、且无从翻页」。
            // 搜索模式不做探测过滤：关键词命中的仓库直接展示，点下载/详情时再找 IPA，
            // 否则 muse 这类普通词前 30 条全无 IPA 会被滤成空（2026-12-31 实测 bug）。
            for attempt in 0...2 {
                var response = try await api.fetchRepos(
                    query: buildSearchQuery(),
                    sort: sort.githubSort,
                    page: page
                )
                guard generation == loadGeneration else { return }
                if isSearching, page == 1, response.items.isEmpty, !usingFallbackQuery {
                    // 「关键词 + ipa」零结果：退回纯关键词再查一次
                    usingFallbackQuery = true
                    response = try await api.fetchRepos(
                        query: buildSearchQuery(),
                        sort: sort.githubSort,
                        page: page
                    )
                    guard generation == loadGeneration else { return }
                }
                lastResponseCount = response.items.count
                if isSearching {
                    probed = response.items.map { IpaRepoItem(repo: $0, sources: []) }
                } else {
                    probed = try await probeRepos(response.items)
                    guard generation == loadGeneration else { return }
                }
                if !probed.isEmpty || lastResponseCount < 30 || attempt == 2 {
                    break
                }
                page += 1
            }

            let merged: [IpaRepoItem]
            if replace {
                merged = probed
            } else {
                let existing = Set(items.map { $0.id })
                merged = items + probed.filter { !existing.contains($0.id) }
            }
            items = merged
            nextPage = lastResponseCount == 30 ? page + 1 : nil
            hasMore = nextPage != nil
            isLoading = false
            isRefreshing = false
            isLoadingMore = false
        } catch {
            guard generation == loadGeneration else { return }
            // 失败/限流如实展示，不再伪装成「没有找到」
            errorMessage = Self.message(from: error)
            isLoading = false
            isRefreshing = false
            isLoadingMore = false
        }
    }

    /// 分批并发探测仓库（每批 6 个）；限流错误向上抛，其余无候选按 nil 过滤
    private func probeRepos(_ repos: [GitHubRepo]) async throws -> [IpaRepoItem] {
        var out: [IpaRepoItem] = []
        let batchSize = 6
        for start in stride(from: 0, to: repos.count, by: batchSize) {
            let end = min(start + batchSize, repos.count)
            let slice = repos[start..<end]
            let batch = try await withThrowingTaskGroup(of: IpaRepoItem?.self) { group in
                for repo in slice {
                    group.addTask { try await self.collector.probeRepo(repo) }
                }
                var collected: [IpaRepoItem] = []
                while let result = try await group.next() {
                    if let result { collected.append(result) }
                }
                return collected
            }
            out.append(contentsOf: batch)
        }
        return out
    }

    private func buildSearchQuery() -> String {
        let clean = activeQuery
            .replacingOccurrences(of: "\"", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty {
            return "ipa archived:false fork:true"
        }
        if usingFallbackQuery {
            return "\(clean) archived:false fork:true"
        }
        // 关键词 + ipa：优先与 iOS/IPA 相关的仓库（如 muse → 22 条含 MUSE-Unofficial-IPA），
        // 零结果时由 loadPage 退回纯关键词。不加引号，多词按 AND 匹配名/简介/topics。
        return "\(clean) ipa archived:false fork:true"
    }

    private static func message(from error: Error) -> String {
        (error as? GitHubError)?.errorDescription ?? error.localizedDescription
    }
}
