import SwiftUI

/// 项目详情页：点仓库卡片主体进入。
/// 包含仓库信息、README 渲染、Releases 列表（.ipa 资产可直接下载）、
/// 以及「在 GitHub 打开」。下载按钮走原候选弹层（onDownload）。
struct RepoDetailView: View {
    let repo: GitHubRepo
    let sources: [IpaSource]
    let onDownload: () -> Void

    @StateObject private var viewModel: RepoDetailViewModel
    @Environment(\.openURL) private var openURL

    init(repo: GitHubRepo, sources: [IpaSource], onDownload: @escaping () -> Void) {
        self.repo = repo
        self.sources = sources
        self.onDownload = onDownload
        _viewModel = StateObject(wrappedValue: RepoDetailViewModel(repo: repo))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                statsSection
                if let topics = repo.topics, !topics.isEmpty {
                    topicsSection(topics)
                }
                actionSection
                releasesSection
                readmeSection
            }
            .padding(16)
        }
        .navigationTitle(repo.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    open(repo.htmlUrl)
                } label: {
                    Image(systemName: "safari")
                }
                .accessibilityLabel("在 GitHub 打开")
            }
        }
        .task {
            await viewModel.loadIfNeeded()
        }
    }

    // MARK: - 头部信息

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                AsyncImageView(url: URL(string: repo.owner.avatarUrl), size: 64)
                VStack(alignment: .leading, spacing: 5) {
                    Text(repo.name)
                        .font(.title3.bold())
                    Text(repo.fullName)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text("@\(repo.owner.login)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            if let description = repo.description, !description.isEmpty {
                TranslatableBlock(original: description) { text in
                    Text(text)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if !sources.isEmpty {
                HStack(spacing: 7) {
                    ForEach(sources, id: \.self) { source in
                        SourceChip(source: source)
                    }
                }
            }
        }
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 18) {
                statItem(icon: "star.fill", value: Format.compactCount(repo.stargazersCount), label: "Star")
                statItem(icon: "tuningfork", value: Format.compactCount(repo.forksCount), label: "Fork")
                if let language = repo.language, !language.isEmpty {
                    statItem(icon: "chevron.left.forwardslash.chevron.right", value: language, label: "语言")
                }
                if let license = repo.license?.displayName {
                    statItem(icon: "doc.text", value: license, label: "许可证")
                }
                Spacer()
            }
            HStack(spacing: 18) {
                if let ago = Format.relativeTime(repo.updatedAt) {
                    Label("更新于 \(ago)", systemImage: "clock")
                }
                if let pushed = Format.relativeTime(repo.pushedAt) {
                    Label("最近提交 \(pushed)", systemImage: "arrow.up.circle")
                }
                if repo.isFork {
                    Label("Fork 仓库", systemImage: "tuningfork")
                }
            }
            .font(.footnote)
            .foregroundColor(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
    }

    private func statItem(icon: String, value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.footnote)
                    .foregroundColor(.blue)
                Text(value)
                    .font(.subheadline.bold())
                    .lineLimit(1)
            }
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }

    private func topicsSection(_ topics: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(topics, id: \.self) { topic in
                    Text(topic)
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(12)
                }
            }
        }
    }

    private var actionSection: some View {
        HStack(spacing: 12) {
            Button {
                onDownload()
            } label: {
                Label("查找 IPA 下载", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)

            Button {
                open(repo.htmlUrl)
            } label: {
                Label("在 GitHub 打开", systemImage: "safari")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Releases

    private var releasesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Releases")
                .font(.headline)

            if !viewModel.releasesLoaded {
                loadingRow("正在加载 Releases…")
            } else if let error = viewModel.releasesError {
                errorRow(error)
            } else if viewModel.releases.isEmpty {
                emptyRow("这个仓库还没有发布 Release。")
            } else {
                ForEach(viewModel.releases) { release in
                    releaseCard(release)
                }
            }
        }
    }

    private func releaseCard(_ release: GitHubRelease) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(release.displayTitle)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                if release.prerelease == true {
                    Text("预发布")
                        .font(.caption2)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.15))
                        .foregroundColor(.orange)
                        .cornerRadius(6)
                }
                Spacer()
            }

            HStack(spacing: 12) {
                Label(release.tagName, systemImage: "tag")
                if let ago = Format.relativeTime(release.publishedAt) {
                    Label(ago, systemImage: "clock")
                }
            }
            .font(.caption)
            .foregroundColor(.secondary)

            if let body = release.body, !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                TranslatableBlock(original: String(body.prefix(4000)), isMarkdown: true) { text in
                    MarkdownView(
                        markdown: text,
                        owner: repo.owner.login,
                        repo: repo.name,
                        branch: repo.defaultBranch)
                }
            }

            let ipaAssets = release.assets.filter { $0.name.lowercased().hasSuffix(".ipa") }
            if ipaAssets.isEmpty {
                Text("此版本没有 .ipa 资产。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                ForEach(ipaAssets) { asset in
                    assetRow(asset)
                }
            }

            if let htmlUrl = release.htmlUrl {
                Button("在 GitHub 查看此版本") { open(htmlUrl) }
                    .font(.footnote)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
    }

    private func assetRow(_ asset: GitHubAsset) -> some View {
        Button {
            open(asset.downloadUrl)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "square.and.arrow.down")
                    .foregroundColor(.blue)
                VStack(alignment: .leading, spacing: 3) {
                    Text(asset.name)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if let size = Format.fileSize(asset.size) {
                        Text(size)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
            .padding(10)
            .background(Color.blue.opacity(0.06))
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }

    // MARK: - README

    private var readmeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("README")
                .font(.headline)

            if !viewModel.readmeLoaded {
                loadingRow("正在加载 README…")
            } else if let error = viewModel.readmeError {
                errorRow(error)
            } else if let readme = viewModel.readme,
                      !readme.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                TranslatableBlock(original: readme, isMarkdown: true) { text in
                    MarkdownView(
                        markdown: text,
                        owner: repo.owner.login,
                        repo: repo.name,
                        branch: repo.defaultBranch)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(14)
                }
            } else {
                emptyRow("这个仓库没有 README。")
            }
        }
    }

    // MARK: - 通用状态行

    private func loadingRow(_ text: String) -> some View {
        HStack(spacing: 10) {
            ProgressView()
            Text(text)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    private func errorRow(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Button("重试") {
                Task { await viewModel.retry() }
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func open(_ string: String) {
        guard let url = URL(string: string) else { return }
        openURL(url)
    }
}
