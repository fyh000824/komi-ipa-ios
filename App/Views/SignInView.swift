import SwiftUI

struct SignInView: View {
    @ObservedObject var viewModel: AuthViewModel
    @State private var showHelp = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 44))
                        .foregroundColor(.blue)

                    Text("需要 GitHub 登录")
                        .font(.title2.bold())
                    Text("登录后才能搜索和浏览 GitHub 上的 IPA 仓库。凭证仅保存在本机。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    SecureField("粘贴 GitHub Token（PAT）", text: $viewModel.inputToken)
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(Color(.systemGray6))
                        .cornerRadius(10)
                        .padding(.horizontal, 24)

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    Button {
                        Task { await viewModel.signIn() }
                    } label: {
                        HStack {
                            if viewModel.isVerifying {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "arrow.right.circle")
                                Text("使用 GitHub Token 登录")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(12)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal, 24)
                    .disabled(viewModel.isVerifying)

                    Button("不知道 Token 怎么获取？") {
                        showHelp.toggle()
                    }
                    .font(.footnote)
                    .foregroundColor(.blue)
                }
                .padding(.top, 40)
            }
            .navigationTitle("IPA 商店")
            .sheet(isPresented: $showHelp) {
                TokenHelpView()
            }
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
                helpStep("5", "生成后复制 ghp_ 开头的 Token，回到本页粘贴登录")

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
