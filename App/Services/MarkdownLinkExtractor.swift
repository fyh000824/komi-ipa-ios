import Foundation

/// 复刻安卓版：从 README markdown 里提取 .ipa 直链，并归一化 GitHub 地址。
enum MarkdownLinkExtractor {

    static func isIpaFileName(_ name: String) -> Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasSuffix(".ipa")
    }

    static func ipaFileName(fromUrl url: String) -> String? {
        let beforeHash = url.components(separatedBy: "#").first ?? url
        let withoutSuffix = beforeHash.components(separatedBy: "?").first ?? beforeHash
        let last = withoutSuffix.trimmingCharacters(in: CharacterSet(charactersIn: "/")).components(separatedBy: "/").last ?? ""
        if last.isEmpty { return nil }
        return isIpaFileName(last) ? last : nil
    }

    static func githubRawFileUrl(owner: String, repo: String, branch: String, path: String) -> String {
        let cleanPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .replacingOccurrences(of: "./", with: "")
        let encBranch = encodePath(branch)
        let encPath = encodePath(cleanPath)
        return "https://github.com/\(owner)/\(repo)/raw/\(encBranch)/\(encPath)"
    }

    /// github.com/{owner}/{repo}/blob/... → /raw/...
    static func normalizeGithubBlobUrl(_ url: String) -> String {
        guard let after = url.components(separatedBy: "://").last else { return url }
        let host = after.components(separatedBy: "/").first?.lowercased() ?? ""
        guard host == "github.com" || host == "www.github.com" else { return url }
        let path = after.components(separatedBy: "/").dropFirst()
        let segments = Array(path)
        guard segments.count >= 5, segments[2] == "blob" else { return url }
    let rest = segments.dropFirst(3).joined(separator: "/")
        return "https://github.com/\(segments.prefix(2).joined(separator: "/"))/raw/\(rest)"
    }

    /// 解析单个链接，返回可下载的 .ipa 地址；不合法返回 nil
    static func resolveIpaDownloadUrl(
        _ rawLink: String,
        owner: String,
        repo: String,
        branch: String
    ) -> String? {
        var link = rawLink
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "<>"))
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if link.isEmpty { return nil }

        let lower = link.lowercased()
        if lower.hasPrefix("#") || lower.hasPrefix("mailto:") || lower.hasPrefix("javascript:")
            || lower.hasPrefix("data:") || lower.hasPrefix("tel:") {
            return nil
        }
        if link.hasPrefix("//") { link = "https:" + link }

        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            let pathPart = link.components(separatedBy: "#").first?.components(separatedBy: "?").first ?? link
            guard ipaFileName(fromUrl: pathPart) != nil else { return nil }
            return normalizeGithubBlobUrl(link)
        }

        var relative = link.components(separatedBy: "#").first?.components(separatedBy: "?").first ?? link
        relative = relative.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if relative.hasPrefix("./") { relative = String(relative.dropFirst(2)) }
        if relative.isEmpty || relative.contains("..") { return nil }
        guard isIpaFileName(relative) else { return nil }
        return githubRawFileUrl(owner: owner, repo: repo, branch: branch, path: relative)
    }

    /// 从 markdown 文本中收集去重后的 .ipa 直链
    static func extractIpaLinks(
        in markdown: String,
        owner: String,
        repo: String,
        branch: String
    ) -> [String] {
        var rawLinks: [String] = []

    // markdown 链接: [text](url)
        if let md = regex(#"\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)"#) {
            md.enumerateMatches(in: markdown, range: NSRange(markdown.startIndex..<markdown.endIndex, in: markdown)) { match, _, _ in
                guard let range = match?.range(at: 1), let str = substring(markdown, range: range) else { return }
                rawLinks.append(str)
            }
        }

        // HTML href="..."
        if let href = regex(#"href\s*=\s*["']([^"']+)["']"#) {
            href.enumerateMatches(in: markdown, range: NSRange(markdown.startIndex..<markdown.endIndex, in: markdown)) { match, _, _ in
                guard let range = match?.range(at: 1), let str = substring(markdown, range: range) else { return }
                rawLinks.append(str)
            }
        }

        // 裸 URL
        if let bare = regex(#"https?://[^\s<>"')\}]+"#) {
            bare.enumerateMatches(in: markdown, range: NSRange(markdown.startIndex..<markdown.endIndex, in: markdown)) { match, _, _ in
                guard let range = match?.range(at: 0), var str = substring(markdown, range: range) else { return }
                str = str.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
                rawLinks.append(str)
            }
        }

        var seen = LinkedHashSet()
        for raw in rawLinks {
            guard let resolved = resolveIpaDownloadUrl(raw, owner: owner, repo: repo, branch: branch) else { continue }
            seen.insert(resolved)
        }
        return seen.order
    }

    // MARK: - 辅助

    private static func encodePath(_ path: String) -> String {
        path.split(separator: "/")
            .filter { !$0.isEmpty }
            .map { $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0) }
            .joined(separator: "/")
    }

    private static func regex(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    private static func substring(_ text: String, range: NSRange) -> String? {
        guard let r = Range(range, in: text) else { return nil }
        return String(text[r])
    }
}

/// 保持插入顺序的字符串集合（去重）
private struct LinkedHashSet {
    private var set = Set<String>()
    private var orderList: [String] = []

    mutating func insert(_ value: String) {
        guard !set.contains(value) else { return }
        set.insert(value)
        orderList.append(value)
    }

    var order: [String] { orderList }
}
