import SwiftUI

/// 登录教程类型：方式一 Token / 方式二设备码授权
enum AuthHelpKind: Identifiable {
    case token
    case deviceFlow

    var id: String {
        switch self {
        case .token: return "token"
        case .deviceFlow: return "deviceFlow"
        }
    }

    var title: String {
        switch self {
        case .token: return "如何获取 Token"
        case .deviceFlow: return "设备码授权教程"
        }
    }
}

/// App 内离线教程页：两种可选登录方式的详细步骤、关键网址与常见报错。
/// 内容全部写死在 App 里，不联网也能看；网址可点击用浏览器打开。
struct AuthHelpView: View {
    let kind: AuthHelpKind
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch kind {
                    case .token:
                        tokenGuide
                    case .deviceFlow:
                        deviceFlowGuide
                    }
                }
                .padding(20)
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    // MARK: - 方式一：Token 教程

    private var tokenGuide: some View {
        VStack(alignment: .leading, spacing: 18) {
            intro("登录是可选的：不登录也能搜索、下载公开 IPA，只是 GitHub 接口限流 60 次/小时；填入 Token 后提高到 5000 次/小时。本 App 只读公开仓库，所以 Token 给最小权限就够了，不要勾任何写权限。")

            sectionTitle("推荐：Fine-grained Token（细粒度，权限最小）")
            step(1, "登录 GitHub 后，打开下面这个网址（点链接直接跳转）：")
            linkButton("github.com/settings/personal-access-tokens/new",
                       url: "https://github.com/settings/personal-access-tokens/new")
            step(2, "Token name 随便起个名字，比如 KomiIpa；Expiration（有效期）按需选，选得越短越安全，到期后重新生成一个即可。")
            step(3, "Resource owner 选你自己的账号。")
            step(4, "Repository access 选「Public repositories (read-only)」（只读公开仓库）。本 App 只搜公开 IPA，这一档就够，不要选 All repositories。")
            step(5, "Permissions（权限）不用额外勾选，保持默认即可。")
            step(6, "拉到页面最底部，点「Generate token」，在确认页再点一次「Generate token」。")
            step(7, "页面会显示一串 github_pat_ 开头的 Token，只显示这一次，立刻点复制图标复制它。")
            step(8, "回到本 App 账号页「方式一」，把 Token 粘贴进输入框，点「保存 Token」。App 会先向 GitHub 校验一次，成功后显示你的用户名。")

            sectionTitle("备选：Classic Token")
            step(1, "打开下面这个网址：")
            linkButton("github.com/settings/tokens/new",
                       url: "https://github.com/settings/tokens/new")
            step(2, "Note 填备注名（如 KomiIpa），Expiration 按需选。")
            step(3, "权限只勾 public_repo（公开仓库访问）这一项，其余全部不要勾。")
            step(4, "点「Generate token」，复制 ghp_ 开头的 Token，回到本 App 粘贴保存。")

            sectionTitle("安全说明")
            bullet("Token 只保存在这台手机本机，不会上传到任何第三方服务器。")
            bullet("不要把 Token 发给任何人、不要截图外发；泄露了立刻去 GitHub 设置页把它删掉（Revoke）再重新生成。")
            bullet("不想用了：在账号页点「清除 Token / 退出」即可回到匿名访问；也可以去 GitHub 把这个 Token 撤销。")
            linkButton("管理 / 撤销已生成的 Token",
                       url: "https://github.com/settings/personal-access-tokens")

            sectionTitle("常见报错")
            faq("保存时提示凭证失效 / 401",
                "多半是 Token 复制不完整（少了首尾字符、多了空格或换行），或 Token 已过期/被撤销。重新复制一遍再保存；还不行就重新生成一个。")
            faq("提示限流（rate limit）",
                "匿名 60 次/小时用完了。保存 Token 后等一分钟再试；已经登录还限流，说明 5000 次/小时也用满了，等整点重置。")
            faq("生成页面打不开 / 找不到入口",
                "确认浏览器已登录 GitHub；也可以手动走：右上角头像 → Settings → 左侧最底部 Developer settings → Personal access tokens。")
        }
    }

    // MARK: - 方式二：设备码授权教程

    private var deviceFlowGuide: some View {
        VStack(alignment: .leading, spacing: 18) {
            intro("设备码授权不用复制 Token：在 GitHub 网页上输入一串设备码确认即可。但它需要一个「你自己创建的 OAuth App」的 Client ID——创建一次，以后一直能用，全程大约 3 分钟。下面一步步来。")

            sectionTitle("第一步：在 GitHub 创建 OAuth App")
            step(1, "登录 GitHub 后，打开下面这个网址（点链接直接跳转）：")
            linkButton("github.com/settings/applications/new",
                       url: "https://github.com/settings/applications/new")
            step(2, "Application name 随便填，比如 KomiIpa。")
            step(3, "Homepage URL 随便填一个网址，比如 https://github.com 。")
            step(4, "Authorization callback URL 也随便填，比如 https://github.com 。设备码授权用不到回调地址，填什么都不影响。")
            step(5, "最关键：勾选「Enable Device Flow」这个复选框。不勾的话后面授权一定会失败。")
            step(6, "点「Register application」完成创建。")
            note("手动找入口的路径：右上角头像 → Settings → 左侧最底部 Developer settings → OAuth Apps → New OAuth App。")

            sectionTitle("第二步：复制 Client ID")
            step(1, "创建成功后页面会显示 Client ID（一串字母数字），点它旁边的复制图标。")
            step(2, "注意：只需要 Client ID，不要点「Generate a new client secret」——本 App 用不到 Client Secret，也绝不要把 Secret 填进任何 App。")

            sectionTitle("第三步：回到本 App 发起授权")
            step(1, "回到账号页「方式二」，把 Client ID 粘贴进输入框。")
            step(2, "点「发起设备码授权」，App 会显示一串 8 位设备码（形如 XXXX-XXXX），15 分钟内有效。")
            step(3, "点「在浏览器打开授权页」，或手动打开下面网址：")
            linkButton("github.com/login/device",
                       url: "https://github.com/login/device")
            step(4, "在网页输入设备码，点 Continue；确认授权范围后点「Authorize」确认授权。")
            step(5, "回到本 App 等几秒，显示「已登录 @你的用户名」就完成了。Client ID 会保存在本机，下次不用再填。")

            sectionTitle("授权范围与安全")
            bullet("本 App 申请的权限是 public_repo（访问公开仓库），只用于提高接口限流、搜索下载公开 IPA，不会改你的仓库。")
            bullet("换来的 access_token 只保存在这台手机本机，不上传第三方服务器。")
            bullet("Client ID 是公开标识，不是密码，保存在本机无妨；真正要保密的是 Client Secret，本流程根本用不到它。")
            bullet("想撤销授权：去 GitHub 的 Authorized OAuth Apps 页面找到你创建的应用并撤销，或在账号页点「清除 Token / 退出」。")
            linkButton("查看 / 撤销已授权的应用",
                       url: "https://github.com/settings/applications")

            sectionTitle("常见报错")
            faq("点发起后报错 / Client ID 无效",
                "检查 Client ID 是否复制完整、有没有混入空格；确认复制的是 Client ID 而不是 Client Secret。")
            faq("提示 Device Flow 未启用 / 授权页打不开",
                "回到 GitHub：Settings → Developer settings → OAuth Apps → 点进你创建的应用，确认「Enable Device Flow」已勾选，保存后再重新发起。")
            faq("设备码过期（expired）",
                "设备码只有 15 分钟有效期。回到本 App 重新点「发起设备码授权」拿新码，再去网页输入。")
            faq("网页上点了拒绝（access_denied）",
                "授权被取消了。重新发起一次，在网页上点 Authorize 确认。")
            faq("一直显示「等待 GitHub 授权…」",
                "确认网页那边已经输入设备码并点了 Authorize；网络不稳时等十几秒。超过 15 分钟还没好，取消后重新发起。")
            faq("组织（Organization）仓库搜不到",
                "如果你的账号属于某个组织且组织限制了 OAuth App，需要组织管理员批准。本 App 只搜公开仓库，一般不受影响。")
        }
    }

    // MARK: - 通用小组件

    private func intro(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .padding(.top, 6)
    }

    private func step(_ index: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(index)")
                .font(.footnote.bold())
                .frame(width: 22, height: 22)
                .background(Color.blue.opacity(0.15))
                .foregroundColor(.blue)
                .clipShape(Circle())
            Text(text)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").font(.subheadline).foregroundColor(.secondary)
            Text(text)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func faq(_ question: String, _ answer: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(question).font(.subheadline.bold())
            Text(answer)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func linkButton(_ label: String, url: String) -> some View {
        Button {
            if let target = URL(string: url) { openURL(target) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "safari")
                Text(label)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Image(systemName: "arrow.up.right.square")
                    .font(.footnote)
            }
            .font(.subheadline)
            .padding(10)
            .background(Color.blue.opacity(0.08))
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
        .foregroundColor(.blue)
        .padding(.leading, 32)
    }
}
