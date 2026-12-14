# IGram

IGram 是 [telegram-macos](https://github.com/TelegramMessenger/telegram-macos) 的 Fork，加入了 [AyuGram](https://github.com/AyuGram/AyuGramDesktop) 风格的功能。入口：设置 ▸ IGram。

## 功能

| 分组 | 功能 | 默认 |
|---|---|---|
| 幽灵模式 | 一键开关，或分别控制：已读回执（含语音、视频消息的“已听”）、故事已看、在线状态、“正在输入”和上传状态。菜单 Telegram ▸ 幽灵模式（⇧⌘G）也能开关 | 关 |
| | 发送消息后立即下线 | 关 |
| | 幽灵模式下回复时把该聊天标为已读 | 开 |
| | 以定时消息发送：幽灵模式全开时，文字、贴纸和转发作为 12 秒后的定时消息发出，不显示在线；需要上传的新图片、视频和文件照常发送 | 关 |
| | 打开故事前询问（发送故事已看时） | 关 |
| 消息记录 | 保留别人删除的消息，时间旁显示 🧹 | 开 |
| | 保留编辑记录，右键已编辑的消息 ▸ 编辑记录 | 开 |
| | 删除和编辑标记：自定义 🧹 和“已编辑”的文字，留空用默认 | 🧹 / 默认 |
| | 已删除的消息：列出当前聊天里保留下来的已删除消息，点一条跳过去；也可以从聊天标题的 ⋯ 菜单打开 | 开着保留删除消息时显示 |
| 聊天 | 消息过滤：按关键词或正则表达式（不区分大小写）隐藏收到的消息，最多 100 条规则；可单独开启“隐藏被拉黑用户的消息”。改动在重新打开聊天后生效 | 关 |
| | 翻译服务：Telegram 或 Google 翻译。Google 不需要 Premium，文字会直接发给 Google | Telegram |
| | 发送贴纸和 GIF 前确认、发送语音消息前确认 | 关 |
| | 消息菜单：逐项隐藏右键菜单里的回复、引用、复制、复制链接、翻译、转发、置顶、选择、编辑、保存、举报、删除 | 全部显示 |
| | 右键消息 ▸ 消息截图（复制到剪贴板）、按钮回调数据（复制）、贴纸包作者（打开资料或复制 ID） | — |
| | 聊天标题的 ⋯ 菜单 ▸ 跳到第一条消息 | — |
| 外观 | 消息时间显示秒 | 关 |
| | 服务消息显示时间 | 关 |
| | 宽消息：气泡最大宽度放大到 1.6 倍 | 关 |
| | 悬浮侧栏：恢复 Telegram 13.5.0 之前的悬浮侧栏，左侧聊天列表四周留 8 像素间距，圆角和窗口圆角同心（窗口圆角减去间距，macOS 26 上是 8，最少 6），曲线与窗口一致；关掉回到上游贴边的样式 | 开 |
| | 头像圆角：圆形、圆角或方形（重启后对已缓存的头像生效） | 圆形 |
| | “未读消息”分隔改成主题强调色的 2 像素细线，文字居中、同为强调色，不带底色 | — |
| | 用输入法打字时，“输入消息…”占位文字在组字开始时就隐藏，不再和拼音重叠 | — |
| | App 图标固定为 MonoBlack，去掉了上游的图标选择（设置 ▸ 外观、空聊天页卡片），也不再从 @macos_app_icons 频道下载图标 | — |
| | 等宽字体：代码块和行内代码使用的字体名，留空用默认 | 默认 |
| | 主播模式：截图、录屏、屏幕共享时隐藏窗口 | 关 |
| | 简洁回复和引用：回复、引用和链接预览不显示表情图案 | 关 |
| 清理 | 隐藏赞助消息（聊天和视频） | 开 |
| | 隐藏故事栏 | 关 |
| | 本地 Telegram Premium（只解锁本机界面） | 关 |
| | 隐藏相似频道：频道里和资料页的相似频道推荐，也包括相似机器人 | 关 |
| 文件夹 | 隐藏“所有聊天”：还有其他文件夹时才隐藏，改为打开第一个文件夹；拖动排序和 ⌘1–⌘9 跟着可见的文件夹走 | 关 |
| | 隐藏文件夹未读数：顶部标签和左侧栏都不显示，文件夹右键菜单里的“标为已读”也一起隐藏 | 关 |
| 工具 | 按 ID 打开资料：输入用户、群组或频道 ID（支持 -100 开头的频道 ID），本机见过的会打开资料页 | — |
| | 将所有聊天标为已读（不含隐藏的聊天） | — |

资料页显示用户 ID 是上游自带功能：设置 ▸ 通用 ▸ Show Profile ID。原生版收到消息时不会因为你在别的设备在线而推迟通知，所以不需要 AyuGram 的“关闭通知延迟”。

在设置里搜索能找到 IGram 的每个选项，点开后会定位到对应的开关。

设置保存在本机（UserDefaults `igram.settings.v1`），编辑记录保存在账号目录的 `igram-edit-history/`。

## 代码组织

为了让上游合并尽量不冲突，新代码放在新文件里，上游文件只加一行左右的挂钩：

- `packages/InAppSettings/Sources/InAppSettings/IGramSettings.swift`：设置存储
- `Telegram-Mac/Assets.xcassets/IGramAppIcon.appiconset` 和 `packages/TelegramUtils/Sources/TelegramUtils/IGramAppIcon.swift`：固定的 App 图标（`common.xcconfig` 里 `TELEGRAM_APP_ICON = IGramAppIcon`），以及关掉图标选择的开关
- `packages/TelegramUtils/Sources/TelegramUtils/IGramFloatingSidebar.swift`：悬浮侧栏的间距和圆角，挂在 `ApplicationContext`（`updateSplitChrome`、`applyWindowChrome`）和 `MainController_View.igramShellCorners`
- `packages/TelegramUtils/Sources/TelegramUtils/IGramRuntime.swift`：幽灵模式、主播模式、删除标记、编辑记录存储，以及界面开关 `IGramInterface`（回复图案、相似频道、文件夹）
- `packages/SettingsUI/Sources/SettingsUI/IGramSettingsSearch.swift`：设置搜索里的 IGram 选项
- `packages/SettingsUI/Sources/SettingsUI/Loom/settings.igram.loom`、`igram.edithistory.loom` 和 `IGramSettingsLoomLibrary.swift`：设置页和编辑记录弹窗
- `packages/LoomTelegram/Sources/LoomTelegram/IGramLibraries.swift`：IGram 的 Loom 库声明
- `packages/TelegramUtils/Sources/TelegramUtils/IGramFeatures.swift`：标记、消息过滤、拉黑名单、已删除消息列表、贴纸包作者、Google 翻译
- `packages/SettingsUI/Sources/SettingsUI/Loom/igram.marks.loom`、`igram.filters.loom`、`igram.menu.loom`、`igram.font.loom`、`igram.openpeer.loom`：设置的子页面
- `packages/ChatUI/Sources/ChatUI/IGramChatMenuItems.swift`：消息右键菜单（编辑记录、消息截图、回调数据、贴纸包作者、隐藏菜单项）、聊天标题菜单、发送前确认
- `packages/ChatUI/Sources/ChatUI/Loom/igram.deleted.loom` 和 `IGramDeletedLoomLibrary.swift`：已删除的消息列表
- `packages/ChatUI/Sources/ChatUI/IGramUnreadDivider.swift`：“未读消息”细线分隔，挂在 `ChatLoomDrawnService.unread` 和 `ChatLoomUnreadRowItem.text`
- `packages/InputView/Sources/InputView/ChatInputTextView.swift`：`InputTextView.setMarkedText`/`unmarkText` 通知输入框刷新占位文字（`igramMarkedTextChanged`）
- `packages/Localization/Sources/Localization/IGramLocalization.swift`：`IGram.*` 字符串的简体中文

## TelegramCore 补丁

防撤回、编辑记录、屏蔽“正在输入”和以定时消息发送需要改 TelegramCore，而它在 `submodules/telegram-ios` 子模块里，不能提交到本仓库。所以这部分以补丁形式保存：

```bash
scripts/igram-core-patch.sh apply
```

```bash
scripts/igram-core-patch.sh check
```

`revert` 撤销补丁，`refresh` 在手动修改 TelegramCore 后重新生成补丁文件。更新 telegram-ios 子模块后先跑 `check`。

## 上游同步

`.github/workflows/sync-upstream.yml` 每天一次（UTC 11:23）把上游 `master` 合并进本仓库的 `master`，也可以手动触发。合并带进了会影响应用的改动时，它会触发一次 `Build IGram`；上游没有新提交、或者只改了文档和工作流时不构建。

- 有冲突时这次运行会失败，摘要里列出冲突文件。在本地解决：`git fetch upstream && git merge upstream/master`，修好后推送。
- 上游改了 `.github/workflows` 时默认令牌推不上去。在仓库页面点一次 Sync fork，或者添加一个 `SYNC_TOKEN` 密钥（对本仓库有 Contents 和 Workflows 写权限的 fine-grained token）。

## 云端构建

`.github/workflows/build.yml` 在 GitHub 托管的 macOS runner（`xcode-27`，Apple Silicon，公开仓库免费）上构建仅限 Apple Silicon（`arm64`）的 `Telegram.app`，并运行本地化生成校验与 `LoomTelegram` 流程测试。所有兼容补丁、Xcode 27 调整、签名团队替换和凭据注入都只在 CI 运行时临时应用，不写入仓库源码。

### 触发方式

- 推送到 `master` 或 `ci/**` 分支，且改动涉及文档（`docs/`、`*.md`）、`.github/` 和 `LICENSE` 以外的文件。只改工作流不会自动构建，需要时手动触发。已经构建成功过的提交再次推送时跳过。
- 手动触发（`workflow_dispatch`），可指定 `configuration`（`Release` / `Debug`，默认 `Release`）、`telegram_ios_ref`、`loom_ref`。
- `Sync upstream` 合并了上游的代码改动后，用 `workflow_dispatch` 在 `master` 上触发（配置了 `SYNC_TOKEN` 时由推送本身触发）。
- 同一分支只保留一个构建：新的运行会取消同一分支上还没跑完的旧运行。
- `checks` 任务（本地化校验和流程测试）通过后才开始 `frameworks` 和 `build`，测试失败时不再白跑两小时的编译。`frameworks` 最长 2 小时、`build` 最长 4 小时后超时。
- GitHub 偶尔在 15 分钟内分配不到 `xcode-27` runner（注解为 “The job was not acquired by Runner”），这样失败的运行会由 `Retry IGram build` 工作流自动重跑失败的任务，只重跑一次。

### 任务划分与缓存

- `frameworks` 任务只负责原生库（tg_owt、FFmpeg、td 等）。缓存键命中时它在几分钟内结束；未命中时先恢复最接近的旧缓存、增量编译，编完立即保存缓存，不受后面应用编译成败影响。
- `build` 任务在一台新的 runner 上恢复这份缓存（缺失即失败），再编译 `Telegram.app`。冷编原生库约 1 小时，单独成一个任务后，应用编译即使失败也不用重编原生库。
- GitHub 的缓存按分支隔离：`master` 存的缓存所有分支都能用，`ci/**` 分支存的只有本分支能用。所以 `master` 至少要成功跑完一次 `frameworks` 任务。
- 应用编译期间每 5 分钟打印一次 runner 的磁盘、内存压力、swap 和占用内存最多的进程（`scripts/ci/runner-health.sh`），失败或取消时再打印一次。
- 托管 runner 只有 3 核 7 GB。“Resolve Package Graph” 要编译约 270 个本地包的 `Package.swift`，冷启动时 swap 会到 3 GB，机器卡到任务被取消。所以 `build` 任务会恢复 SwiftPM 的清单缓存（`~/Library/Caches/org.swift.swiftpm/manifests`），并且无论成功、失败还是取消都会保存一次：即使这次被取消，已编好的清单也会留给下一次。同时关闭 Spotlight 索引，减少额外的 IO。
- SwiftPM 的清单缓存以环境变量为键，而 GitHub 每次运行都会设置不同的 `GITHUB_*`、`RUNNER_*`、`ACTIONS_*` 变量，导致缓存从来不命中、每次都重编所有清单（约 25 分钟）。所以 `scripts/ci/build-app.sh` 在去掉这些变量的环境里运行 `xcodebuild`，并在日志里打印传给它的变量名和值的摘要，方便对比两次运行。
- Lean 同步核心代码（`SyncCore/SwiftPMGenerated` 和 `Sources/State/Core/SwiftPMGenerated`）生成一次约 8 分钟。上游脚本的时间戳在 CI 上永远对不上，所以每次都重新生成。`scripts/ci/lean-sync-core-cache.py` 按 telegram-ios 提交、IGram 的补丁和 SyncCore 包内容算缓存键，命中时恢复生成结果和 Lean 工具链，并替上游脚本写好时间戳，让它跳过生成。

### Secrets 与 Variables 配置

在仓库 Settings ▸ Secrets and variables ▸ Actions 中配置：

| 类型 | 名称 | 说明 |
|---|---|---|
| Variable | `APPLE_TEAM_ID` | Apple 开发者团队 ID（例如 `DR3D7VMQ32`）；只要设置它，CI 就会把团队 ID 替换进 `Config.swift`、`tools/agent-harness` 里的 `LocalAgentClient.swift` 和 entitlements，供本机或云端签名沿用对应 App Group 容器 |
| Secret | `MACOS_CERTIFICATE_P12_BASE64` | 可选；若希望云端直接签名，填入从本机钥匙串导出的 `Apple Development` 证书 `.p12` Base64 内容 |
| Secret | `MACOS_CERTIFICATE_PASSWORD` | 可选；配合 `MACOS_CERTIFICATE_P12_BASE64` 使用的 `.p12` 密码 |
| Secret | `TELEGRAM_API_ID` | 可选；个人 Telegram `api_id`（必须与 `TELEGRAM_API_HASH` 和 `ARTIFACT_PASSWORD` 同时配置） |
| Secret | `TELEGRAM_API_HASH` | 可选；个人 Telegram `api_hash` |
| Secret | `ARTIFACT_PASSWORD` | 可选（注入 API 凭据时必填）；设置后产物会以 `7z a -p -mhe=on` 加密为 `.7z` 再上传，避免公开仓库的 artifact 泄露凭据 |
| Variable | `TELEGRAM_IOS_REF` | 可选；覆盖默认的公开 `Telegram-iOS` 提交哈希 |
| Variable | `LOOM_REF` | 可选；覆盖默认的 `packages/Loom` 检出策略 |

- **本地签名（推荐，不上传证书到云端）**：仅配置 Variable `APPLE_TEAM_ID`（如 `DR3D7VMQ32`），CI 以 `CODE_SIGNING_ALLOWED=NO` 出包但已将团队 ID 编入二进制。下载解压后在本机执行：

```bash
bash scripts/ci/sign-local.sh /path/to/IGram.app
```

  脚本会自动使用本机钥匙串中的 `Apple Development` 证书由内而外重签全部动态库、XPC 服务、分享扩展和主程序，去除隔离属性，并直接沿用本机现有的 `~/Library/Group Containers/<TEAM_ID>.ru.keepcoder.Telegram` 登录会话。
- **未签名产物**：未签名或 ad-hoc 签名的应用会被 macOS App Group 容器保护拦截，无法正常读写数据，必须先本地签名或配置云端证书后使用。

### 下载与运行产物

- 在对应 Actions 运行页面的 **Artifacts** 下载 `IGram-<短sha>-<配置>`（保留 14 天）。
- 若启用了 `ARTIFACT_PASSWORD`，下载后得到 `.7z` 加密包，先执行 `7z x IGram-*.7z` 解密得到 `.zip`，再解压出 `IGram.app`（较早的构建里叫 `Telegram.app`）。
- 本地签名直接运行 `bash scripts/ci/sign-local.sh IGram.app`（脚本会自动移除 `com.apple.quarantine`）；若使用云端开发证书签名，产物未经 Apple 公证，首次运行前需去除隔离属性或在 Finder 中右键 ▸ 打开：

```bash
xattr -dr com.apple.quarantine IGram.app
```

### 自动更新

IGram 自己检查更新，不在电脑上常驻任何任务：

- 启动时不检查。打开 设置 ▸ 更新（或菜单 Telegram ▸ Check for Updates…）时，向 GitHub 查询 `master` 最新一次成功的 Build IGram 运行，和 `Info.plist` 里的 `IGramCommit` 比较。页面显示当前版本和提交；有新构建时显示它的标题和提交，点“下载更新”开始；页面上的“检查更新”可随时再查。
- 这个页面就是上游的 `settings.appupdate`，`AppUpdateViewController` 在 `IGramUpdater.isAvailable` 时改用 `IGramUpdater.libraries()` 提供状态和动作。
- 点“下载更新”后，IGram 运行应用里自带的 `Contents/Resources/IGramUpdater/update.sh prepare`：用 `gh` 下载产物，用钥匙串里的密码解密，再用本机的 Apple Development 证书和随包附带的 entitlements 签名，放到 `~/Library/Caches/IGramUpdater/staged/`。
- 准备好后 IGram 退出，`update.sh install` 等它退出，把新版换到同一个文件夹里的 `IGram.app`（第一次会把 `Telegram.app` 换成 `IGram.app`），旧版留在 `~/Library/Caches/IGramUpdater/previous/`，然后重新打开 IGram。失败时页面上显示错误，日志在 `~/Library/Logs/IGramUpdater.log`。
- 需要本机已安装并登录 `gh`、安装 `7z`、钥匙串里有 Apple Development 证书。产物密码只需存一次：`bash scripts/igram-updater/set-password.sh`（存为钥匙串项目 `IGramUpdater` / `artifact-password`）。
- CI 打包时把应用改名为 `IGram.app`，`CFBundleName` 和 `CFBundleDisplayName` 设为 IGram，写入 `IGramCommit` 和 `IGramRepository`，并带上更新脚本。Bundle ID 仍是 `ru.keepcoder.Telegram`，所以登录数据、设置和钥匙串都沿用原来的。
- CI 用 `GITHUB` 编译条件构建，关闭官方 Telegram 的更新器，避免它把 IGram 换成官方版本。
- 也可以在终端手动更新：`bash scripts/igram-updater/update.sh --check` 查看已安装和最新的提交，不带参数运行则下载并安装最新构建（IGram 正在运行时会询问是否立即重启）。

### 上游同步与子模块兼容维护

- 上游同步可能会把 `submodules/telegram-ios` 的 gitlink 移动到新的私有 GitLab 提交。CI 会忽略该私有 gitlink，始终从公开的 `TelegramMessenger/Telegram-iOS` 克隆并检出 `TELEGRAM_IOS_REF`（默认 `4334a025cfdfcbf10ed5d98d5f07914797e7c19f`），仅初始化原生库所需的 4 个嵌套子模块（`td`、`dav1d`、`mtproto-engine`、`wallet-engine`），然后先运行上游的 `scripts/prepare-telegram-ios.sh`（应用 `scripts/telegram-ios-macos.patch`），再应用 `patches/telegram-ios/igram-core-hooks.patch`。上游自 13.5.0 起已把 gitlink 固定到这个公开提交并自带兼容补丁，所以原来的 `patches/telegram-ios/public-compat.patch` 已删除。
- 当上游 macOS 代码开始依赖更新版 `TelegramCore` 导致云端编译失败时，调高 `TELEGRAM_IOS_REF`，再在对应的公开 `Telegram-iOS` 提交上执行 `scripts/igram-core-patch.sh refresh` 刷新 IGram 钩子补丁（先运行 `sh scripts/prepare-telegram-ios.sh`，让钩子补丁基于上游补丁之后的代码）。
- 若未指定 `LOOM_REF` 且仓库固定的 `packages/Loom` 提交是 `b4dfc82248e316d1c81fcc5b0c6c8c7fcde54471` 的祖先，CI 会自动检出 `b4dfc822` 以补齐 `.bendsBottom`；等上游将 Loom 升级超过该提交后，此回退会自动失效。
