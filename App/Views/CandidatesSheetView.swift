import SwiftUI

struct CandidatesSheetView: View {
    let sheet: CandidatesSheet
    let onDismiss: () -> Void
    let onSelect: (IpaCandidate) -> Void
    let onRetry: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(sheet.repo.fullName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("点击条目可在浏览器打开下载直链。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if sheet.isLoading {
                loadingRow
                } else if let error = sheet.errorMessage {
                errorRow(error)
                } else if sheet.candidates.isEmpty {
                emptyRow
                } else {
                rows
                }
            }
            .navigationTitle("IPA 候选")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { onDismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var loadingRow: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text("正在查找 IPA...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .listRowSeparator(.hidden)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private func errorRow(_ message: String) -> some View {
        VStack(spacing: 12) {
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button("重试") { onRetry() }
                .buttonStyle(.bordered)
        }
        .listRowSeparator(.hidden)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private var emptyRow: some View {
        Text("未找到可下载的 IPA")
            .font(.subheadline)
            .foregroundColor(.secondary)
            .listRowSeparator(.hidden)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
    }

    private var rows: some View {
        ForEach(sheet.candidates) { candidate in
            Button {
                onSelect(candidate)
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(candidate.fileName)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .lineLimit(2)
                        HStack(spacing: 8) {
                            SourceChip(source: candidate.source)
                            if let meta = Self.meta(candidate), !meta.isEmpty {
                                Text(meta)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    Spacer()
                    Image(systemName: "square.and.arrow.down")
                        .foregroundColor(.blue)
                }
            }
            .listRowSeparator(.hidden)
        }
    }

    private static func meta(_ candidate: IpaCandidate) -> String? {
        let parts = [candidate.version, Format.fileSize(candidate.sizeBytes)]
            .compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
