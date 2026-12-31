import SwiftUI
import Translation

/// 可翻译文本块：右上角「翻译」按钮，点一下译成中文，再点切回原文。
/// 用 iOS 系统 Translation 框架（iOS 17.4+，端侧离线、免 Key、不发第三方）；
/// 低版本显示提示。Markdown 模式分段翻译，代码块/链接/行内代码不译。
struct TranslatableBlock<Content: View>: View {
    let original: String
    var isMarkdown = false
    var compact = false
    @ViewBuilder let content: (String) -> Content

    init(
        original: String,
        isMarkdown: Bool = false,
        compact: Bool = false,
        @ViewBuilder content: @escaping (String) -> Content
    ) {
        self.original = original
        self.isMarkdown = isMarkdown
        self.compact = compact
        self.content = content
    }

    @State private var translated: String?
    @State private var showTranslated = false
    @State private var isTranslating = false
    @State private var progress: Double = 0
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            HStack(spacing: 8) {
                Spacer()
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption2)
                        .foregroundColor(.red)
                        .lineLimit(1)
                }
                translateButton
            }
            content(showTranslated ? (translated ?? original) : original)
        }
    }

    @ViewBuilder
    private var translateButton: some View {
        if translated != nil {
            Button {
                showTranslated.toggle()
            } label: {
                Label(showTranslated ? "原文" : "译文", systemImage: "translate")
                    .font(compact ? .caption2 : .footnote)
            }
            .buttonStyle(.borderless)
        } else if #available(iOS 17.4, *) {
            SystemTranslateButton(
                text: original,
                isMarkdown: isMarkdown,
                compact: compact,
                hasError: errorMessage != nil,
                isTranslating: $isTranslating,
                progress: $progress
            ) { result in
                isTranslating = false
                switch result {
                case .success(let text):
                    translated = text
                    showTranslated = true
                    errorMessage = nil
                case .failure:
                    errorMessage = "翻译失败，请重试"
                }
            }
        } else {
            Text("翻译需 iOS 17.4+")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

/// 系统翻译按钮（iOS 17.4+）：通过 translationTask 拿到 TranslationSession 后分段翻译。
@available(iOS 17.4, *)
private struct SystemTranslateButton: View {
    let text: String
    let isMarkdown: Bool
    let compact: Bool
    let hasError: Bool
    @Binding var isTranslating: Bool
    @Binding var progress: Double
    let onResult: (Result<String, Error>) -> Void

    init(
        text: String,
        isMarkdown: Bool,
        compact: Bool,
        hasError: Bool,
        isTranslating: Binding<Bool>,
        progress: Binding<Double>,
        onResult: @escaping (Result<String, Error>) -> Void
    ) {
        self.text = text
        self.isMarkdown = isMarkdown
        self.compact = compact
        self.hasError = hasError
        self._isTranslating = isTranslating
        self._progress = progress
        self.onResult = onResult
    }

    @State private var configuration: TranslationSession.Configuration?
    @State private var pending = false

    var body: some View {
        Button {
            start()
        } label: {
            if isTranslating {
                HStack(spacing: 5) {
                    ProgressView()
                        .controlSize(.small)
                    Text(progress > 0 && progress < 1
                         ? "翻译中 \(Int(progress * 100))%"
                         : "翻译中…")
                        .font(compact ? .caption2 : .footnote)
                }
            } else {
                Label(hasError ? "重试翻译" : "翻译", systemImage: "translate")
                    .font(compact ? .caption2 : .footnote)
            }
        }
        .buttonStyle(.borderless)
        .disabled(isTranslating)
        .translationTask(configuration) { session in
            guard pending else { return }
            pending = false
            do {
                let output = try await Self.translate(
                    text, isMarkdown: isMarkdown, session: session
                ) { fraction in
                    Task { @MainActor in progress = fraction }
                }
                await MainActor.run { onResult(.success(output)) }
            } catch {
                await MainActor.run { onResult(.failure(error)) }
            }
        }
    }

    private func start() {
        isTranslating = true
        progress = 0
        pending = true
        if configuration == nil {
            configuration = TranslationSession.Configuration(
                source: Locale.Language(identifier: "en"),
                target: Locale.Language(identifier: "zh-Hans")
            )
        } else {
            configuration?.invalidate()
        }
    }

    // MARK: - 分段翻译

    /// Markdown：代码围栏原样保留，其余按行攒段（≤800 字）逐段译；
    /// 行内代码、链接地址、裸 URL 用占位符保护，译完还原。
    private static func translate(
        _ text: String,
        isMarkdown: Bool,
        session: TranslationSession,
        onProgress: @escaping (Double) -> Void
    ) async throws -> String {
        let segments = segments(of: text, isMarkdown: isMarkdown)
        let translatableCount = max(segments.filter { $0.translate }.count, 1)
        var done = 0
        var output: [String] = []
        for segment in segments {
            if segment.translate {
                output.append(try await translateChunk(segment.text, session: session))
                done += 1
                onProgress(Double(done) / Double(translatableCount))
            } else {
                output.append(segment.text)
            }
        }
        return output.joined()
    }

    private struct Segment {
        let text: String
        let translate: Bool
    }

    private static func segments(of text: String, isMarkdown: Bool) -> [Segment] {
        guard isMarkdown else {
            return chunked(text, limit: 1000).map { Segment(text: $0, translate: true) }
        }
        var result: [Segment] = []
        var buffer = ""
        var inFence = false
        func flush() {
            if !buffer.isEmpty {
                result.append(contentsOf: chunked(buffer, limit: 800).map {
                    Segment(text: $0, translate: true)
                })
                buffer = ""
            }
        }
        for line in text.components(separatedBy: "\n") {
            let isFenceLine = line.trimmingCharacters(in: .whitespaces).hasPrefix("```")
            if isFenceLine && !inFence {
                flush()
                inFence = true
                result.append(Segment(text: line + "\n", translate: false))
            } else if isFenceLine && inFence {
                inFence = false
                result.append(Segment(text: line + "\n", translate: false))
            } else if inFence {
                result.append(Segment(text: line + "\n", translate: false))
            } else {
                buffer += line + "\n"
                if buffer.count >= 800 { flush() }
            }
        }
        flush()
        return result
    }

    private static func chunked(_ text: String, limit: Int) -> [String] {
        guard text.count > limit else { return [text] }
        var chunks: [String] = []
        var current = ""
        for paragraph in text.components(separatedBy: "\n") {
            let piece = paragraph + "\n"
            if current.count + piece.count > limit, !current.isEmpty {
                chunks.append(current)
                current = ""
            }
            current += piece
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    private static func translateChunk(
        _ chunk: String,
        session: TranslationSession
    ) async throws -> String {
        // 没有成词的英文（纯符号/数字/链接）不送译
        guard chunk.range(of: "[A-Za-z]{2,}", options: .regularExpression) != nil else {
            return chunk
        }
        let (protected, placeholders) = protect(chunk)
        let response = try await session.translate(protected)
        var restored = response.targetText
        for (index, original) in placeholders.enumerated() {
            restored = restored.replacingOccurrences(of: "⟦\(index)⟧", with: original)
        }
        return restored
    }

    /// 保护行内代码、markdown 链接地址、裸 URL、图片语法不被翻译破坏
    private static func protect(_ text: String) -> (String, [String]) {
        var placeholders: [String] = []
        var result = text
        let patterns = [
            "`[^`\\n]+`",                 // 行内代码
            "!\\[[^\\]]*\\]\\([^)]+\\)",  // 图片
            "\\]\\([^)]+\\)",             // 链接地址部分 ](url)
            "https?://[^\\s)]+",         // 裸 URL
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(result.startIndex..., in: result)
            let matches = regex.matches(in: result, range: range).reversed()
            for match in matches {
                guard let swiftRange = Range(match.range, in: result) else { continue }
                let original = String(result[swiftRange])
                if original.contains("⟦") { continue }
                let token = "⟦\(placeholders.count)⟧"
                placeholders.append(original)
                result.replaceSubrange(swiftRange, with: token)
            }
        }
        return (result, placeholders)
    }
}
