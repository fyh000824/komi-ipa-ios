import SwiftUI

/// 账号 / 可选登录页。登录不是使用前提：匿名即可搜索下载公开仓库，
/// 保存 Token 仅用于把访问限流从 60 次/小时提高到 5000 次/小时。
struct AccountSheetView: View {
    @ObservedObject var viewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showHelp = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    statusCard

                    if viewModel.hasToken {
                        signOutSection
                    } else {
                        optionalSignInSection
                    }
                }
                .padding(20)
            }
            .navigationTitle("账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showHelp) {
                TokenHelpView()
            }
        }
    }

    // MARK: - 状态卡

    private var statusCard: some View {
        HStack(spacing: 14) {
            Image(systemName: viewModel.hasToken ? "person.crop.circle.fill" : "person.crop.circle")
                .font(.system(size: 36))
                .foregroundColor(.blue)
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.hasToken ? "已登录" : "匿名访问")
                    .font(.headline)
                Text(statusSubtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(14)
    }

    private var statusSubtitle: String {
        if viewModel.hasToken {
            return viewModel.currentLogin.map { "@\($0)" } ?? "已保存 Token"
        }
        return "公开内容仍可正常搜索下载；匿名限流 60 次/小时"
    }

    // MARK: - 未登录：可选填 Token

    private var optionalSignInSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("登录是可选的")
                .font(.headline)
            Text("不登录也能搜索和下载 GitHub 上的公开 IPA。填入 Token 后，接口限流提高到 5000 次/小时，凭证只保存在本机。")
                .font(.subheadline)
                .foregroundColor(.secondary)

            SecureField("粘贴 GitHub Token（PAT）", text: $viewModel.inputToken)
                .textInputAutocapitalization(.none)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(10)

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(.red)
            }

            Button {
                Task { await viewModel.signIn() }
            } label: {
                HStack {
                    if viewModel.isVerifying {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.right.circle")
                        Text("保存 Token")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(12)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isVerifying)

            Button("不知道 Token 怎么获取？") {
                showHelp.toggle()
            }
            .font(.footnote)
            .foregroundColor(.blue)
        }
    }

    // MARK: - 已登录：退出

    private var signOutSection: some View {
        VStack(spacing: 12) {
            Text("Token 已保存，退出后回到匿名访问。")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button(role: .destructive) {
                viewModel.signOut()
            } label: {
                HStack {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                    Text("清除 Token / 退出")
                }
                .frame(maxWidth: .infinity)
                .padding(12)
            }
            .buttonStyle(.bordered)
        }
    }
}

/// 获取 PAT 的说明页
private struct TokenHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    helpStep("1", "打开 GitHub → 右上角头像 → Settings")
                    helpStep("2", "最底部 Developer settings → Personal access tokens → Tokens (classic)")
                    helpStep("3", "Generate new token (classic)，给个备注名，有效期按需选择")
                    helpStep("4", "权限勾选公开仓库只读即可（public_repo / repo 下的读取项）")
                    helpStep("5", "生成后复制 ghp_ 开头的 Token，回到本页保存")

                    Text("说明：Token 只用于调用 GitHub 公开接口、提高访问限流；不会上传到第三方服务器。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .padding(20)
            }
            .navigationTitle("如何获取 Token")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func helpStep(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(index)
                .font(.footnote.bold())
                .frame(width: 22, height: 22)
                .background(Color.blue.opacity(0.15))
                .foregroundColor(.blue)
                .clipShape(Circle())
            Text(text).font(.subheadline)
        }
    }
}
