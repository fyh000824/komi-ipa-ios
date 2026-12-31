import Foundation

/// 复刻安卓版 IpaRepositoryImpl：探测仓库有哪些 .ipa，并收集候选列表。
final class IpaCollector: Sendable {
    static let shared = IpaCollector()
    private let api = GitHubAPI.shared

    private init() {}

    /// 探测单个仓库：无任何 IPA 候选则返回 nil。
    /// 限流错误向上抛（让 UI 显示真实原因），其余失败按无候选处理。
    func probeRepo(_ repo: GitHubRepo) async throws -> IpaRepoItem? {
        let candidates: [IpaCandidate]
        do {
            candidates = try await collectCandidates(
                owner: repo.owner.login,
                repo: repo.name,
                branch: repo.defaultBranch,
                includeSecondary: false
            )
        } catch let error as GitHubError {
            if case .rateLimit = error { throw error }
            return nil
        } catch {
            return nil
        }
        if candidates.isEmpty { return nil }
        let sources = Array(Set(candidates.map { $0.source })).sorted { $0.rawValue < $1.rawValue }
        return IpaRepoItem(repo: repo, sources: sources)
    }

    /// 收集一个仓库的全部 IPA 候选（按下载地址去重）。
    func collectCandidates(
        owner: String,
        repo: String,
        branch: String,
        includeSecondary: Bool
    ) async throws -> [IpaCandidate] {
        var result: [IpaCandidate] = []

        // 1. Release 资产
        do {
            let releases = try await api.fetchReleases(owner: owner, repo: repo)
            for release in releases where !(release.draft ?? false) {
                for asset in release.assets where MarkdownLinkExtractor.isIpaFileName(asset.name) {
                    result.append(IpaCandidate(
                        source: .release,
                        fileName: asset.name,
                        downloadUrl: asset.downloadUrl,
                        version: release.tagName,
                        sizeBytes: asset.size,
                        publishedAt: release.publishedAt
                    ))
                }
            }
        } catch let error as GitHubError {
            if case .rateLimit = error { throw error }
            // 其他来源失败按无候选处理
        } catch {
            // 忽略
        }

        // 2. 源码树 / README（需要补充，或 Release 为空时）
        if includeSecondary || result.isEmpty {
            result.append(contentsOf: await treeCandidates(owner: owner, repo: repo, branch: branch))
            result.append(contentsOf: await readmeCandidates(owner: owner, repo: repo, branch: branch))
        }

        // 去重
        var seen = Set<String>()
        return result.filter { seen.insert($0.downloadUrl).inserted }
    }

    // MARK: - 来源

    private func treeCandidates(owner: String, repo: String, branch: String) async -> [IpaCandidate] {
        guard !branch.isEmpty else { return [] }
    let tree: GitTreeResponse
        do {
            tree = try await api.fetchTree(owner: owner, repo: repo, branch: branch)
        } catch {
            return []
        }
        var out: [IpaCandidate] = []
        for entry in tree.tree where entry.type == "blob" && MarkdownLinkExtractor.isIpaFileName(entry.path) {
            let fileName = entry.path.components(separatedBy: "/").last ?? entry.path
            out.append(IpaCandidate(
                source: .sourceTree,
                fileName: fileName,
                downloadUrl: MarkdownLinkExtractor.githubRawFileUrl(
                    owner: owner, repo: repo, branch: branch, path: entry.path
                ),
                version: nil,
                sizeBytes: entry.size,
                publishedAt: nil
            ))
            if out.count >= 10 { break }
        }
        return out
    }

    private func readmeCandidates(owner: String, repo: String, branch: String) async -> [IpaCandidate] {
        guard let markdown = try? await api.fetchReadme(owner: owner, repo: repo) else { return [] }
        guard markdown.lowercased().contains(".ipa") else { return [] }

        let links = MarkdownLinkExtractor.extractIpaLinks(
            in: markdown, owner: owner, repo: repo, branch: branch
        )
        var out: [IpaCandidate] = []
        for url in links.prefix(10) {
            guard let fileName = MarkdownLinkExtractor.ipaFileName(fromUrl: url) else { continue }
            out.append(IpaCandidate(
                source: .readme,
                fileName: fileName,
                downloadUrl: url,
                version: nil,
                sizeBytes: nil,
                publishedAt: nil
            ))
        }
        return out
    }
}
