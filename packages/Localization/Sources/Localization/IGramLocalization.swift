import Foundation

private let igramSimplifiedChinese: [String: String] = [
    "IGram.Settings.Title": "IGram",
    "IGram.Settings.Ghost.Header": "幽灵模式",
    "IGram.Settings.Ghost.Toggle": "幽灵模式",
    "IGram.Settings.Ghost.ReadMessages": "发送已读回执",
    "IGram.Settings.Ghost.ReadStories": "发送故事已看",
    "IGram.Settings.Ghost.Online": "发送在线状态",
    "IGram.Settings.Ghost.Typing": "发送“正在输入”和上传状态",
    "IGram.Settings.Ghost.OfflineAfterOnline": "发送消息后立即下线",
    "IGram.Settings.Ghost.MarkReadAfterAction": "回复时将聊天标为已读",
    "IGram.Settings.Ghost.Footer": "开启幽灵模式会关闭下面四项。你读过的消息在服务器上仍是未读，对方看不到你在线或正在输入。",
    "IGram.Settings.Ghost.Scheduled": "以定时消息发送",
    "IGram.Settings.Ghost.StoryAlert": "打开故事前询问",
    "IGram.Settings.Ghost.ExtraFooter": "幽灵模式开启时，“以定时消息发送”会把文字、贴纸和转发设为 12 秒后发送的定时消息，这样你不会显示在线。新的图片、视频和文件仍正常发送。“打开故事前询问”会在发送故事已看时，于打开故事前提醒你。",
    "IGram.StoryAlert.Title": "查看故事？",
    "IGram.StoryAlert.Text": "作者会看到你看过这条故事。选择“关闭已看”会直接打开且不告诉作者，之后也保持不发送故事已看。",
    "IGram.StoryAlert.View": "查看",
    "IGram.StoryAlert.WithoutViews": "关闭已看",
    "IGram.Menu.GhostMode": "幽灵模式",
    "IGram.Settings.History.Header": "消息记录",
    "IGram.Settings.History.SaveDeleted": "保留被删除的消息",
    "IGram.Settings.History.SaveEdits": "保留编辑记录",
    "IGram.Settings.History.Footer": "别人删除的消息会留在聊天里，时间旁显示 %@。右键已编辑的消息可查看之前的版本。",
    "IGram.Settings.Appearance.Header": "外观",
    "IGram.Settings.Appearance.Seconds": "消息时间显示秒",
    "IGram.Settings.Appearance.Streamer": "主播模式",
    "IGram.Settings.Appearance.SimpleReplies": "简洁回复和引用",
    "IGram.Settings.Appearance.Footer": "主播模式会在截图、录屏和屏幕共享中隐藏 Telegram 的窗口。简洁回复和引用会去掉回复、引用和链接预览里的表情图案。",
    "IGram.Settings.CleanUp.Header": "清理",
    "IGram.Settings.CleanUp.DisableAds": "隐藏赞助消息",
    "IGram.Settings.CleanUp.DisableStories": "隐藏故事",
    "IGram.Settings.CleanUp.LocalPremium": "本地 Telegram Premium",
    "IGram.Settings.CleanUp.HideSimilar": "隐藏相似频道",
    "IGram.Settings.CleanUp.Footer": "本地 Premium 只在这台 Mac 上解锁 Premium 专属的界面，需要 Telegram 服务器支持的功能仍不可用。隐藏相似频道也会隐藏相似机器人。",
    "IGram.Settings.Folders.Header": "文件夹",
    "IGram.Settings.Folders.HideAllChats": "隐藏“所有聊天”文件夹",
    "IGram.Settings.Folders.HideCounters": "隐藏文件夹未读数",
    "IGram.Settings.Folders.Footer": "只有在你还有其他文件夹时才会隐藏“所有聊天”，并改为打开第一个文件夹。隐藏未读数后，文件夹右键菜单里也不再显示“标为已读”。",
    "IGram.Settings.Reset": "恢复默认设置",
    "IGram.Menu.EditHistory": "编辑记录",
    "IGram.EditHistory.Title": "编辑记录",
    "IGram.EditHistory.Current": "当前版本",
    "IGram.EditHistory.Edited": "编辑于 %@",
    "IGram.EditHistory.Empty": "没有保存到更早的版本。",
]

private func igramIsChinese(_ language: Language?) -> Bool {
    guard let language else { return false }
    let code = language.languageCode.lowercased()
    if code.hasPrefix("zh") { return true }
    return language.customPluralizationCode?.lowercased().hasPrefix("zh") == true
}

func igramLocalizedString(_ key: String, primary: Language, secondary: Language?) -> String? {
    guard key.hasPrefix("IGram.") else { return nil }
    guard igramIsChinese(primary) || igramIsChinese(secondary) else { return nil }
    return igramSimplifiedChinese[key]
}
