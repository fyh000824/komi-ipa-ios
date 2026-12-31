import SwiftUI

extension CandidatesSheet: Identifiable {
    var id: Int { repo.id }
}

struct IpaFeedView: View {
    @ObservedObject var ipa: IpaViewModel
    @ObservedObject var auth: AuthViewModel
    @State private var showAccount = false
    @State private var selectedItem: IpaRepoItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                sortChips
                content
            }
            .navigationTitle("IPA 商店")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAccount = true
                    } label: {
                        Image(systemName: "person.crop.circle")
                    }
                }
            }
            .sheet(isPresented: $showAccount) {
                AccountSheetView(viewModel: auth)
            }
            .navigationDestination(item: $selectedItem) { item in
                RepoDetailView(repo: item.repo, sources: item.sources) {
                    Task { await ipa.openCandidates(item.repo) }
                }
            }
            .sheet(item: $ipa.sheet) { sheet in
                CandidatesSheetView(
                    sheet: sheet,
                    onDismiss: { ipa.dismissCandidates() },
                    onSelect: { openCandidate($0) },
                    onRetry: { Task { await ipa.retryCandidates() } }
                )
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("搜索 IPA 仓库", text: $ipa.query)
                .textInputAutocapitalization(.none)
                .autocorrectionDisabled()
                .onSubmit { ipa.submitSearch() }
            if !ipa.query.isEmpty {
                Button {
                    ipa.clearQuery()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(10)
        .background(Color(.systemGray6))
        .cornerRadius(10)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private var sortChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(IpaSort.allCases, id: \.self) { sort in
                    Button {
                        ipa.selectSort(sort)
                    } label: {
                        Text(sort.label)
                            .font(.footnote)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(ipa.sort == sort ? Color.blue : Color(.systemGray6))
                            .foregroundColor(ipa.sort == sort ? .white : .primary)
                            .cornerRadius(16)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var content: some View {
        if ipa.isLoading {
            VStack(spacing: 12) {
                ProgressView()
                Text(ipa.activeQuery.isEmpty ? "正在加载…" : "正在搜索「\(ipa.activeQuery)」…")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = ipa.errorMessage, ipa.items.isEmpty {
            errorView(error)
        } else if ipa.items.isEmpty {
            emptyView
        } else {
            VStack(spacing: 0) {
                if let error = ipa.errorMessage {
                    errorBanner(error)
                }
                List {
                ForEach(ipa.items) { item in
                    RepoCardView(
                        item: item,
                        onTap: { selectedItem = item },
                        onDownload: { Task { await ipa.openCandidates(item.repo) } }
                    )
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    .onAppear {
                        if item.id == ipa.items.last?.id {
                            Task { await ipa.loadMore() }
                        }
                    }
                }
                if ipa.isLoadingMore {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .listRowSeparator(.hidden)
                }
                }
                .listStyle(.plain)
                .refreshable {
                    await ipa.refresh()
                }
            }
        }
    }

    private var emptyView: some View {
        VStack(spacing: 14) {
            Text(ipa.activeQuery.isEmpty
                 ? "没有找到 IPA 仓库"
                 : "没有找到与「\(ipa.activeQuery)」相关的仓库")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            if !ipa.activeQuery.isEmpty {
                Button("清除搜索") {
                    ipa.clearQuery()
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Text(message)
                .font(.footnote)
                .foregroundColor(.red)
                .lineLimit(2)
            Spacer()
            Button("重试") {
                Task { await ipa.retry() }
            }
            .font(.footnote)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.red.opacity(0.08))
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 14) {
            Text("加载失败")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button("重试") {
                Task { await ipa.retry() }
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func openCandidate(_ candidate: IpaCandidate) {
        guard let url = URL(string: candidate.downloadUrl) else { return }
        UIApplication.shared.open(url)
    }
}
