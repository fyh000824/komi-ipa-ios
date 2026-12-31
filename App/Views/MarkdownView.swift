import SwiftUI

/// 轻量 Markdown 渲染（无第三方依赖）：标题 / 段落 / 列表 / 引用 / 代码块 /
/// 分隔线 / 图片 / 表格（等宽文本）/ 行内链接与强调（AttributedString）。
/// 相对路径图片转 raw URL，相对路径链接转 GitHub blob URL。
struct MarkdownView: View {
    let markdown: String
    /// 相对路径解析基准：owner / repo / 默认分支
    let owner: String
    let repo: String
    let branch: String

    private var blocks: [MarkdownBlock] {
        MarkdownParser.parse(markdown, owner: owner, repo: repo, branch: branch)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            inlineText(text)
                .font(headingFont(level))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, level <= 2 ? 8 : 4)
        case .paragraph(let text):
            inlineText(text)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .listItem(let marker, let text):
            HStack(alignment: .top, spacing: 8) {
                Text(marker)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(minWidth: 18, alignment: .trailing)
                inlineText(text)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .quote(let text):
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.secondary.opacity(0.4))
                    .frame(width: 3)
                inlineText(text)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .code(let text):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(text)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemGray6))
            .cornerRadius(10)
        case .image(let url, let alt):
            MarkdownImageView(url: url, alt: alt)
        case .divider:
            Divider()
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .title2.bold()
        case 2: return .title3.bold()
        case 3: return .headline
        default: return .subheadline.bold()
        }
    }

    /// 行内渲染：链接 / 粗体 / 斜体 / 行内代码交给 AttributedString；
    /// 解析失败时退回纯文本（去掉常见标记）。
    private func inlineText(_ text: String) -> Text {
        let resolved = MarkdownParser.resolveInlineLinks(
            text, owner: owner, repo: repo, branch: branch)
        if let attributed = try? AttributedString(
            markdown: resolved,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return Text(attributed)
        }
        return Text(MarkdownParser.stripInlineMarkers(resolved))
    }
}

/// README 里的图片：异步加载，失败时显示占位与 alt 文本
private struct MarkdownImageView: View {
    let url: URL
    let alt: String

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .cornerRadius(8)
            case .failure:
                placeholder
            case .empty:
                HStack(spacing: 8) {
                    ProgressView()
                    if !alt.isEmpty {
                        Text(alt).font(.footnote).foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
            @unknown default:
                placeholder
            }
        }
    }

    private var placeholder: some View {
        HStack(spacing: 8) {
            Image(systemName: "photo")
                .foregroundColor(.secondary)
            Text(alt.isEmpty ? "图片加载失败" : alt)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

// MARK: - 解析

enum MarkdownBlock: Equatable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case listItem(marker: String, text: String)
    case quote(String)
    case code(String)
    case image(url: URL, alt: String)
    case divider
}

enum MarkdownParser {

    /// 超长 README 截断，避免渲染卡顿（详情页会注明）
    static let maxCharacters = 80_000

    static func parse(_ markdown: String, owner: String, repo: String, branch: String) -> [MarkdownBlock] {
        var source = markdown
        var truncated = false
        if source.count > maxCharacters {
            source = String(source.prefix(maxCharacters))
            truncated = true
        }

        var blocks: [MarkdownBlock] = []
        var paragraphLines: [String] = []
        var codeLines: [String]? = nil

        func flushParagraph() {
            guard !paragraphLines.isEmpty else { return }
            let text = paragraphLines.joined(separator: " ")
                .trimmingCharacters(in: .whitespaces)
            paragraphLines = []
            if !text.isEmpty { blocks.append(.paragraph(text)) }
        }

        let lines = source.components(separatedBy: "\n")
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)

            // 代码块开关
            if line.hasPrefix("```") || line.hasPrefix("~~~") {
                if let collected = codeLines {
                    blocks.append(.code(collected.joined(separator: "\n")))
                    codeLines = nil
                } else {
                    flushParagraph()
                    codeLines = []
                }
                continue
            }
            if codeLines != nil {
                codeLines?.append(rawLine)
                continue
            }

            if line.isEmpty {
                flushParagraph()
                continue
            }

            // 分隔线
            if line == "---" || line == "***" || line == "___" {
                flushParagraph()
                blocks.append(.divider)
                continue
            }

            // 标题
            if let heading = parseHeading(line) {
                flushParagraph()
                blocks.append(heading)
                continue
            }

            // 引用
            if line.hasPrefix(">") {
                flushParagraph()
                let text = String(line.dropFirst())
                    .trimmingCharacters(in: .whitespaces)
                if !text.isEmpty { blocks.append(.quote(text)) }
                continue
            }

            // 图片（含 [![alt](img)](link) 徽章式写法、<img> 标签）
            let images = extractImages(from: line, owner: owner, repo: repo, branch: branch)
            if !images.isEmpty {
                flushParagraph()
                for image in images { blocks.append(image) }
                let rest = stripImages(from: line)
                    .trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty { paragraphLines.append(rest) }
                continue
            }

            // 列表项
            if let item = parseListItem(line) {
                flushParagraph()
                blocks.append(item)
                continue
            }

            // 表格行：按等宽代码块呈现（跳过 |---| 分隔行）
            if line.hasPrefix("|") {
                if isTableSeparator(line) { continue }
                flushParagraph()
                blocks.append(.code(line))
                continue
            }

            // 普通段落行（去掉 HTML 标签）
            let cleaned = stripHTMLTags(line)
                .trimmingCharacters(in: .whitespaces)
            if !cleaned.isEmpty {
                paragraphLines.append(cleaned)
            }
        }

        if let collected = codeLines, !collected.isEmpty {
            blocks.append(.code(collected.joined(separator: "\n")))
        }
        flushParagraph()

        if truncated {
            blocks.append(.paragraph("（README 过长，已截断显示，完整内容请点右上角在 GitHub 打开。）"))
        }
        return blocks
    }

    // MARK: 行级解析

    private static func parseHeading(_ line: String) -> MarkdownBlock? {
        var level = 0
        for ch in line {
            if ch == "#" { level += 1 } else { break }
        }
        guard level >= 1, level <= 6 else { return nil }
        let rest = String(line.dropFirst(level))
        guard rest.hasPrefix(" ") else { return nil }
        let text = rest.trimmingCharacters(in: .whitespaces)
            .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            .trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return .heading(level: level, text: stripHTMLTags(text))
    }

    private static func parseListItem(_ line: String) -> MarkdownBlock? {
        for prefix in ["- ", "* ", "+ "] where line.hasPrefix(prefix) {
            var text = String(line.dropFirst(prefix.count))
            // 任务列表 - [ ] / - [x]
            if text.hasPrefix("[ ] ") {
                text = "☐ " + String(text.dropFirst(4))
            } else if text.hasPrefix("[x] ") || text.hasPrefix("[X] ") {
                text = "☑ " + String(text.dropFirst(4))
            }
            return .listItem(marker: "•", text: stripHTMLTags(text))
        }
        // 有序列表 1. / 1)
        let digits = line.prefix(while: { $0.isNumber })
        if !digits.isEmpty, digits.count <= 3 {
            let rest = String(line.dropFirst(digits.count))
            if rest.hasPrefix(". ") || rest.hasPrefix(") ") {
                let text = String(rest.dropFirst(2))
                return .listItem(marker: "\(digits).", text: stripHTMLTags(text))
            }
        }
        return nil
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "|-: ")
        return line.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    // MARK: 图片

    private static func extractImages(from line: String, owner: String, repo: String, branch: String) -> [MarkdownBlock] {
        var out: [MarkdownBlock] = []

        // Markdown 图片 ![alt](url)
        if let regex = try? NSRegularExpression(pattern: #"!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)"#) {
            let ns = line as NSString
            for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let alt = ns.substring(with: match.range(at: 1))
                let raw = ns.substring(with: match.range(at: 2))
                if let url = resolveImageURL(raw, owner: owner, repo: repo, branch: branch) {
                    out.append(.image(url: url, alt: alt))
                }
            }
        }

        // HTML 图片 <img src="...">
        if out.isEmpty,
           let regex = try? NSRegularExpression(pattern: #"<img[^>]+src=["']([^"']+)["']"#) {
            let ns = line as NSString
            for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let raw = ns.substring(with: match.range(at: 1))
                if let url = resolveImageURL(raw, owner: owner, repo: repo, branch: branch) {
                    out.append(.image(url: url, alt: ""))
                }
            }
        }
        return out
    }

    private static func stripImages(from line: String) -> String {
        var text = line
        // [![alt](img)](link) 整体去掉
        text = replaceRegex(in: text, pattern: #"\[!\[[^\]]*\]\([^)]*\)\]\([^)]*\)"#, with: "")
        text = replaceRegex(in: text, pattern: #"!\[[^\]]*\]\([^)]*\)"#, with: "")
        text = replaceRegex(in: text, pattern: #"<img[^>]*>"#, with: "")
        return stripHTMLTags(text)
    }

    // MARK: URL 解析

    /// 图片相对路径 → raw.githubusercontent.com；github blob 页 → raw
    static func resolveImageURL(_ raw: String, owner: String, repo: String, branch: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("data:") else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            if trimmed.contains("github.com/"), trimmed.contains("/blob/") {
                let rawURL = trimmed
                    .replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
                    .replacingOccurrences(of: "/blob/", with: "/")
                return URL(string: rawURL)
            }
            return URL(string: trimmed)
        }
        let path = trimmed.hasPrefix("/") ? String(trimmed.dropFirst())
            : (trimmed.hasPrefix("./") ? String(trimmed.dropFirst(2)) : trimmed)
        return URL(string: "https://raw.githubusercontent.com/\(owner)/\(repo)/\(branch)/\(path)")
    }

    /// 行内链接相对路径 → GitHub blob URL；锚点 → 仓库页锚点
    static func resolveInlineLinks(_ text: String, owner: String, repo: String, branch: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"\[([^\]]+)\]\(([^)\s]+)\)"#) else {
            return text
        }
        let ns = text as NSString
        var result = text
        // 从后往前替换，避免 range 偏移
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).reversed() {
            let label = ns.substring(with: match.range(at: 1))
            let raw = ns.substring(with: match.range(at: 2))
            let resolved: String
            if raw.hasPrefix("http://") || raw.hasPrefix("https://") || raw.hasPrefix("mailto:") {
                resolved = raw
            } else if raw.hasPrefix("#") {
                resolved = "https://github.com/\(owner)/\(repo)\(raw)"
            } else {
                let path = raw.hasPrefix("/") ? String(raw.dropFirst())
                    : (raw.hasPrefix("./") ? String(raw.dropFirst(2)) : raw)
                resolved = "https://github.com/\(owner)/\(repo)/blob/\(branch)/\(path)"
            }
            let replacement = "[\(label)](\(resolved))"
            result = (result as NSString).replacingCharacters(in: match.range, with: replacement)
        }
        return result
    }

    // MARK: 文本清理

    static func stripHTMLTags(_ text: String) -> String {
        var result = replaceRegex(in: text, pattern: #"<br\s*/?>"#, with: " ")
        result = replaceRegex(in: result, pattern: #"<[^>]+>"#, with: "")
        return result
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }

    static func stripInlineMarkers(_ text: String) -> String {
        var result = replaceRegex(in: text, pattern: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1")
        result = result
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "`", with: "")
        return result
    }

    private static func replaceRegex(in text: String, pattern: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        return regex.stringByReplacingMatches(
            in: text,
            range: NSRange(location: 0, length: (text as NSString).length),
            withTemplate: template)
    }
}
