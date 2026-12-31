# KomiIpa（iOS 版 IPA 商店客户端）

复刻安卓 KomiStore-IPA 的 **IPA 专区**：在 iPhone 上搜索 GitHub 上公开的 `.ipa`，浏览热门/最新/最近更新榜单，点进仓库查看 Release / 源码 / README 里的 IPA 候选，点击即可在浏览器打开下载直链。

> 仓库：https://github.com/fyh000824/komi-ipa-ios ｜ Actions：https://github.com/fyh000824/komi-ipa-ios/actions
> 当前产物：Actions 页面最新 run 的 artifact `KomiIpa-unsigned`（未签名，14 天后过期，重新跑 workflow 可再生成）。

> 仅索引 GitHub 公开仓库中的 `.ipa` 直链；不上传、不托管、不签名 IPA。下载到的 IPA 仍需自行签名侧载安装。

## 功能对齐安卓版

- 默认匿名打开即用，不强制登录；账号页提供两种可选登录方式（粘贴 Token、设备码授权），仅用于提高 API 限流。
- 榜单：热门（stars）/ 最近更新（updated）/ 最新发布（releases）。
- 关键词搜索（仓库名 / 描述 / topics）：输入停顿 500ms 自动搜（回车立即搜），查询为「关键词 + ipa」优先相关仓库、零结果自动退回纯关键词；搜索结果不做 IPA 预探测过滤（点下载/详情时再找），普通词也能出结果。分页加载、下拉刷新、加载更多、错误重试、限流提示（失败显示真实原因，与真无结果区分）。
- 仓库卡片：头像、名称、作者、语言、描述、IPA 来源标签、Star 数、更新时间。
- 项目详情页：点卡片主体进入，含作者头像、简介、Star/Fork/语言/许可证/topics、更新与最近提交时间、README 渲染（标题/段落/列表/链接/图片/代码块，相对路径自动转 raw/blob URL）、Releases 列表（版本、发布时间、更新说明、每个 `.ipa` 资产大小与下载按钮）、在 GitHub 打开。README 与 Releases 进入详情时并行各拉一次，省匿名限流。
- 英文翻译：详情页简介、每个 Release 更新说明、README 及列表卡片简介旁有「翻译」按钮，点一下译成中文、再点切回原文。用 iOS 系统 Translation 框架（iOS 17.4+，端侧离线、免 Key；首次可能需下载语言包），Markdown 分段翻译且代码块/链接不译；低版本提示不支持。
- 登录教程：账号页两种方式都有 App 内离线详细教程（编号步骤 + 可点击网址 + 常见报错）——Token 推荐 fine-grained 只读公开仓库；设备码讲清创建 OAuth App、勾 Enable Device Flow、复制 Client ID、网页输设备码全流程。
- 候选弹层（点卡片下载按钮或详情页「查找 IPA 下载」）：按三类来源收集 `.ipa`：
  - **Release**：Release 资产（版本号、大小、发布时间）
  - **源码**：Git 树中递归命中的 `.ipa`
  - **README**：markdown 链接 / href / 裸 URL 中提取的 `.ipa` 直链（GitHub blob 地址自动归一化为 raw）
- 点击候选 → Safari 打开下载直链。

## 技术栈

- Swift 5 + SwiftUI，async/await + URLSession，无第三方依赖。
- 工程用 XcodeGen 的 `project.yml` 描述（无 Mac 时也能维护源码，在 runner 上生成 `.xcodeproj`）。
- 目录：

```
App/
├── KomiIpaApp.swift          # 入口
├── Models/                   # GitHub REST 模型 + IPA 领域模型
├── Services/                 # 会话存储、GitHub API、IPA 收集器、Markdown 链接提取
├── ViewModels/               # 登录态、榜单/候选状态机
├── Views/                    # 根视图、账号页、登录教程、主列表、卡片、详情页、Markdown 渲染、候选弹层
├── Extensions/               # 异步头像
└── Resources/Info.plist
```

## 云端打包（无 Mac，GitHub Actions）

`.github/workflows/build-ipa.yml` 在 macOS runner 上：
1. 选最新 Xcode → 安装 XcodeGen → `xcodegen generate`
2. 禁用签名 `xcodebuild build`（`CODE_SIGNING_ALLOWED=NO`）
3. 把 `.app` 塞进 `Payload/` 打成**未签名 IPA**，上传为 Actions artifact。

触发方式：推送到 `main`，或 Actions 页面手动 `Run workflow`。产物名 `KomiIpa-unsigned`。

> 产出的是**未签名 IPA**，不能直接装手机，需要下面的侧载步骤。

## 装到 iPhone（iOS 17/18，iPhone 12+）

免费 Apple ID 方案（7 天到期需重签）：
1. 从 Actions artifact 下载 `KomiIpa-unsigned.ipa`。
2. 手机端用 SideStore / Feather / Quill，或电脑用 Sideloadly，导入该 IPA 并用自己的 Apple ID 签名。
3. 安装后在「设置 → 通用 → VPN 与设备管理」信任描述文件。

> 有付费 Apple Developer 账号（$99/年）后，可在 Actions 上导入证书与描述文件，改为直接出可安装的签名 IPA。

## 说明与限制

- 匿名限流 60 次/小时，登录后 5000 次/小时；凭证只保存在本机，401 失效后自动清除并回到匿名。
- 可选登录：① 粘贴 PAT（Tokens classic，公开仓库只读即可）；② GitHub Device Flow 设备码授权（需在 OAuth App / GitHub App 启用 Device Flow，并在账号页填入 Client ID）。
- 工程暂未带 App 图标，构建时用系统占位图标；如需可后续在 `Assets.xcassets` 添加。
- 未在本机 Linux 编译过；首次以 GitHub Actions macOS runner 构建结果为准。
