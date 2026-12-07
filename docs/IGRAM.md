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
| 外观 | 消息时间显示秒 | 关 |
| | 主播模式：截图、录屏、屏幕共享时隐藏窗口 | 关 |
| 清理 | 隐藏赞助消息（聊天和视频） | 开 |
| | 隐藏故事栏 | 关 |
| | 本地 Telegram Premium（只解锁本机界面） | 关 |

资料页显示用户 ID 是上游自带功能：设置 ▸ 通用 ▸ Show Profile ID。

设置保存在本机（UserDefaults `igram.settings.v1`），编辑记录保存在账号目录的 `igram-edit-history/`。

## 代码组织

为了让上游合并尽量不冲突，新代码放在新文件里，上游文件只加一行左右的挂钩：

- `packages/InAppSettings/Sources/InAppSettings/IGramSettings.swift`：设置存储
- `packages/TelegramUtils/Sources/TelegramUtils/IGramRuntime.swift`：幽灵模式、主播模式、删除标记、编辑记录存储
- `packages/SettingsUI/Sources/SettingsUI/Loom/settings.igram.loom`、`igram.edithistory.loom` 和 `IGramSettingsLoomLibrary.swift`：设置页和编辑记录弹窗
- `packages/LoomTelegram/Sources/LoomTelegram/IGramLibraries.swift`：两个 Loom 库的声明
- `packages/ChatUI/Sources/ChatUI/IGramChatMenuItems.swift`：消息右键菜单里的“编辑记录”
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

`.github/workflows/sync-upstream.yml` 每 6 小时把上游 `master` 合并进本仓库的 `master`。

- 有冲突时这次运行会失败，摘要里列出冲突文件。在本地解决：`git fetch upstream && git merge upstream/master`，修好后推送。
- 上游改了 `.github/workflows` 时默认令牌推不上去。在仓库页面点一次 Sync fork，或者添加一个 `SYNC_TOKEN` 密钥（对本仓库有 Contents 和 Workflows 写权限的 fine-grained token）。
