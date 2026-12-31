import SwiftUI

struct RepoCardView: View {
    let item: IpaRepoItem
    /// 点卡片主体 → 项目详情页
    let onTap: () -> Void
    /// 点下载按钮 → IPA 候选弹层（原功能不变）
    let onDownload: () -> Void

    var repo: GitHubRepo { item.repo }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 12) {
                AsyncImageView(url: URL(string: repo.owner.avatarUrl))
                VStack(alignment: .leading, spacing: 5) {
                    Text(repo.name)
                        .font(.headline)
                        .lineLimit(1)
                    HStack(spacing: 7) {
                        Text("@\(repo.owner.login)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        if let language = repo.language, !language.isEmpty {
                            Text(language)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                Spacer()
            }

            if let description = repo.description, !description.isEmpty {
                TranslatableBlock(original: description, compact: true) { text in
                    Text(text)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                }
            }

            HStack(spacing: 7) {
                if item.sources.isEmpty {
                    // 搜索结果未预先探测，点下载按钮时再找 IPA
                    Text("点下载查找 IPA")
                        .font(.caption2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(.systemGray6))
                        .foregroundColor(.secondary)
                        .cornerRadius(6)
                } else {
                    ForEach(item.sources, id: \.self) { source in
                        SourceChip(source: source)
                    }
                }
            }

            Divider()

            HStack(spacing: 13) {
                Label(Format.compactCount(repo.stargazersCount), systemImage: "star")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                if let ago = Format.relativeTime(repo.updatedAt) {
                    Label(ago, systemImage: "clock")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button {
                    onDownload()
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 17))
                        .foregroundColor(.blue)
                        .padding(8)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("查找 IPA 下载")
            }
        }
        .padding(15)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
    }
}

struct SourceChip: View {
    let source: IpaSource

    var body: some View {
        Text(source.label)
            .font(.caption2)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.blue.opacity(0.12))
            .foregroundColor(.blue)
            .cornerRadius(6)
    }
}
