# 交接说明（Handoff）— KomiIpa iOS

> 给后续接手的 AI / 开发者：这份文档自包含，读完即可继续开发、构建和出包。

## 1. 当前状态（2026-12-31）

- 目标：复刻安卓 KomiStore-IPA 的「IPA 专区」，做成原生 **SwiftUI iOS App**，在 iPhone 上搜索 GitHub 公开 `.ipa`、浏览榜单、查看候选并跳转浏览器下载直链。
- **最新一次 GitHub Actions 构建已成功**，产出未签名 IPA；源码与 workflow 已全部推送到远端 main，本地与远端提交一致。
- 产品形态：**默认匿名打开即用，不强制登录**；账号页把登录做成可选项，用于提高 GitHub API 限流。

## 2. 云端入口

- GitHub 仓库：https://github.com/fyh000824/komi-ipa-ios
- Actions 流水线：https://github.com/fyh000824/komi-ipa-ios/actions
- 账号：`fyh000824`
- 最新成功 run：`52798073739`；artifact：`KomiIpa-unsigned`（artifact id `18260332185`）。artifact 14 天后过期，重跑 workflow 可再生。
- 本地工程根目录：`/home/user/Doubao/chats/38444220128165890/komi-ipa-ios/`
- 本地留存 IPA：`dist/KomiIpa-unsigned.ipa`（未签名，被 .gitignore 排除，不入库）。

## 3. 已实现功能

- 匿名访问：打开即进榜单，无登录门禁。
- 三个榜单：热门（stars）/ 最近更新（updated）/ 最新发布（releases）。
- 关键词搜索（仓库名/描述/topics），分页、下拉刷新、加载更多、错误重试、限流提示。
- 搜索修复（2026-12-31，用户反馈搜 muse 显示「没有找到 IPA 仓库」）：根因是搜索结果逐个探测 IPA、无候选即过滤，muse 前 30 条（按 updated）全无 IPA 被滤空且空列表无法翻页（GitHub API 实测 `"muse" archived:false fork:true` total=128014，查询本身没问题）。现：搜索模式不做探测过滤、直接展示命中仓库（卡片标「点下载查找 IPA」）；查询改为「关键词 ipa archived:false fork:true」（muse→22 条），零结果退回纯关键词；输入停顿 500ms 防抖自动搜；榜单整页被过滤时自动多翻最多 2 页；探测限流错误向上抛、UI 显示真实原因+重试，与真无结果区分；请求代号防旧结果覆盖新搜索。
- 仓库卡片：头像、名称、作者、语言、描述、IPA 来源标签、Star 数、更新时间。
- 候选弹层：三类来源去重收集 `.ipa` —— Release 资产 / Git 源码树 / README markdown 链接；点击直链用 Safari 打开。
- 可选登录（账号页，右上角头像进入）：
  - **方式一：粘贴 PAT**。校验 `GET /user` 通过后保存到本机 UserDefaults。
  - **方式二：Device Flow 设备码授权**。`POST /login/device/code` 取设备码 → 界面展示 user_code、可一键打开授权页 → 轮询 `/login/oauth/access_token` 拿 access_token，再补取登录名。
- 凭证失效处理：请求遇 401 且本地有 Token 时，后台自动清除，回到匿名，不阻断浏览。
- 项目详情页（2026-12-31 新增）：点卡片主体进入 `RepoDetailView`，下载按钮仍开候选弹层。详情含仓库信息（star/fork/language/license/topics/更新时间，license 与 pushed_at 由搜索接口一并返回、不额外发请求）、README 渲染（`MarkdownView` 轻量自渲染：标题/段落/列表/引用/代码块/分隔线/图片/表格等宽文本，行内链接走 AttributedString，相对图片转 raw URL、相对链接转 blob URL，超 8 万字截断）、Releases 列表（版本/时间/更新说明/.ipa 资产大小与下载）、在 GitHub 打开。`RepoDetailViewModel` 进入时并行拉 README + Releases 各一次，各自独立成败与重试。
- 英文翻译（2026-12-31 新增）：`TranslationViews.swift` 的 `TranslatableBlock`，详情页简介/Release 说明/README + 卡片简介各有翻译按钮，译文/原文切换。用系统 Translation 框架（部署目标 iOS 17.0，翻译需 iOS 18+，低版本显示提示），端侧离线免 Key；Markdown 分段（≤800 字）翻译，代码围栏不译，行内代码/链接地址/图片/裸 URL 占位符保护；翻译中显示进度、失败可重试。源语言固定 en→zh-Hans。
- 登录教程（2026-12-31 新增）：`AuthHelpView` App 内离线教程，账号页两种方式各有入口。Token：fine-grained 只读公开仓库（推荐）+ classic public_repo 备选；设备码：创建 OAuth App（Homepage/Callback 随便填、必须勾 Enable Device Flow）、复制 Client ID（不要 Client Secret）、粘回 App 发起、github.com/login/device 输码授权、权限范围与常见报错。关键网址可点击打开。
- 顺带修复：粘贴 PAT 保存前校验原先没带上待校验 Token（`fetchUserLogin` 用的是本地旧凭证，匿名时必 401）；现 `fetchUserLogin(token:)` 显式传参，`authorized` 不覆盖调用方已设的 Authorization。

## 4. 技术栈与工程结构

- Swift 5 + SwiftUI，async/await + URLSession，**无第三方依赖**。
- XcodeGen `project.yml` 描述工程（runner 上 `xcodegen generate` 生成 `.xcodeproj`），便于在无 Mac 的 Linux 环境维护源码。
- Bundle ID：`com.fyh000824.komiipa`；Display Name：`IPA 商店`；版本 1.0.0 (build 1)；最低 iOS 17。

```
App/
├── KomiIpaApp.swift            # @main 入口
├── Models/                     # GitHub REST 模型 + IPA 领域模型
├── Services/
│   ├── GitHubSession.swift     # 可选凭证 / Client ID 本地存储（UserDefaults）
│   ├── GitHubAPI.swift         # REST 封装、限流与 401 清理
│   ├── DeviceFlowService.swift # OAuth Device Flow 请求与轮询
│   ├── IpaCollector.swift      # 探测仓库、三类来源收集候选
│   └── MarkdownLinkExtractor.swift
├── ViewModels/
│   ├── AuthViewModel.swift    # 可选登录态、设备码轮询状态机
│   └── IpaViewModel.swift      # 榜单 / 搜索 / 候选弹层状态
├── Views/
│   ├── RootView.swift          # 直接进 Feed（无门禁）
│   ├── IpaFeedView.swift       # 主列表 + 右上角账号入口
│   ├── AccountSheetView.swift # 账号页：两种可选登录方式
│   ├── AuthHelpView.swift     # 登录教程（Token / 设备码，离线）
│   ├── RepoCardView.swift     # 卡片主体→详情，下载按钮→候选弹层
│   ├── RepoDetailView.swift   # 项目详情页
│   ├── MarkdownView.swift     # 轻量 Markdown 渲染
│   ├── CandidatesSheetView.swift
│   └── Format+Utils.swift
├── Extensions/AsyncImageView.swift
└── Resources/Info.plist
.github/workflows/build-ipa.yml # 云端出包流水线
project.yml                     # XcodeGen 工程描述
```

## 5. 云端出包链路（无 Mac）

workflow `runs-on: macos-latest`：
1. Checkout → 选最新 Xcode → `brew install xcodegen` → `xcodegen generate`。
2. 禁用签名 `xcodebuild build`（`CODE_SIGNING_ALLOWED=NO` 等）。
3. 找 `*.app` 塞进 `Payload/` 打成未签名 `.ipa`，上传 artifact `KomiIpa-unsigned`。
- 触发：push 到 main，或 Actions 页手动 `Run workflow`（`workflow_dispatch`）。
- 注意：免费账户 macOS runner 排队不稳定，push 触发的 run 可能长时间 queued；若排队卡住，取消后手动 dispatch 一个，通常更快分到 runner。

## 6. 侧载安装（未签名 IPA）

产物是**未签名 IPA**，不能直接装手机。免费 Apple ID 方案（7 天到期需重签）：
- 手机端 SideStore / Feather / Quill，或电脑端 Sideloadly，导入 IPA 用自己的 Apple ID 重签；
- 装后在「设置 → 通用 → VPN 与设备管理」信任描述文件。
- 有付费 $99 开发者账号后，可在 Actions 导入证书/描述文件，改为出可直接安装的签名包。

## 7. 待办 / 可选后续（当前未实现）

- 真机网络行为未实测：限流、头像加载、README 解析、设备码轮询只在编译层验证过。
- Device Flow 需要一个**已启用 Device Flow 的 OAuth App / GitHub App 的 Client ID**；账号页可填入并本地保存，未配置时该方式不可用。
- 暂无 App 图标（系统占位图标）；未加 `Assets.xcassets`。
- 仓库详情页已做（见上）；未做网页授权码流程（那需要后端 + client_secret，公开 App 不能内置 secret）。
- 设备码授权的 Device Flow 目前 scope 为 `public_repo`，如需私有仓库权限再调整。

## 8. 已踩过的编译坑（本机 Linux 无 swiftc，只能靠 Actions 日志迭代）

- `HTTPMaximumConnectionsPerHost` 已改名 `httpMaximumConnectionsPerHost`（URLSessionConfiguration 用驼峰）。
- 逃逸闭包内访问实例成员要显式 `self.`；链式 optional 不能再链式调方法，先解构 `?? fallback`。
- init 形参名遮蔽同属性时，闭包里写 `session.$token` 取到的是 optional 形参，要显式 `self.session.$token`。
- `URLSession.data(for:)` 返回 `URLResponse`，必须 `guard let http = response as? HTTPURLResponse`，不能直接声明成 `HTTPURLResponse` 解构。
- `Data.prefix(n)` 是切片 `Data.SubSequence`，`String(data:)` 只接受 `Data`：用 `String(data: Data(data.prefix(200)), encoding: .utf8) ?? ""`。
- 多分支 if/else 末尾要有兜底 return。

## 9. 凭据与安全（重要）

- **不要把任何 Token / secret 提交进仓库或写进 .git/config**。历史 PAT 由用户本人保管；接手方若需要调用 GitHub API，向用户索取新的 classic PAT（scope 含 `repo`、`workflow`）。
- Git over HTTPS 推送用 credential store 临时授权，用完删除凭证文件并 unset helper，不要内嵌 `https://user:token@github.com/`。
- OAuth Client ID 属于应用公开标识，可存本机；client_secret 绝不放进公开 App。

## 10. 接手后的典型动作

1. `git clone https://github.com/fyh000824/komi-ipa-ios.git`
2. 改源码 → 提交 → push main（或手动 dispatch workflow）。
3. 在 Actions 等成功，下载 artifact 里的 `KomiIpa-unsigned.ipa`。
4. 侧载重签安装到真机验证。
5. 编译失败时拉 `GET /actions/jobs/{jobId}/logs`（跟随重定向 `-L`），grep `error:` 定位。
