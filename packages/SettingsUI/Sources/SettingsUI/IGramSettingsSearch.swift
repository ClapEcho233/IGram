import Cocoa
import InputDataUI
import LoomCore
import TelegramContext

func igramSearchableItems<Context: AccountContextProtocol>(context: Context) -> [SettingsSearchableItem<Context>] {
    let page = L.iGram.settingsTitle
    let ghost = L.iGram.settingsGhostHeader
    let history = L.iGram.settingsHistoryHeader
    let appearance = L.iGram.settingsAppearanceHeader
    let cleanUp = L.iGram.settingsCleanUpHeader
    let folders = L.iGram.settingsFoldersHeader
    let chats = L.iGram.settingsChatsHeader
    let tools = L.iGram.settingsToolsHeader
    let rows: [(id: Int32, focus: String, title: String, section: String?)] = [
        (0, "", page, nil),
        (1, "ghost", L.iGram.settingsGhostToggle, ghost),
        (2, "sendReadMessages", L.iGram.settingsGhostReadMessages, ghost),
        (3, "sendReadStories", L.iGram.settingsGhostReadStories, ghost),
        (4, "sendOnlinePackets", L.iGram.settingsGhostOnline, ghost),
        (5, "sendTypingStatus", L.iGram.settingsGhostTyping, ghost),
        (6, "sendOfflineAfterOnline", L.iGram.settingsGhostOfflineAfterOnline, ghost),
        (7, "markReadAfterAction", L.iGram.settingsGhostMarkReadAfterAction, ghost),
        (8, "useScheduledMessages", L.iGram.settingsGhostScheduled, ghost),
        (9, "alertBeforeOpeningStory", L.iGram.settingsGhostStoryAlert, ghost),
        (10, "saveDeletedMessages", L.iGram.settingsHistorySaveDeleted, history),
        (11, "saveEditsHistory", L.iGram.settingsHistorySaveEdits, history),
        (12, "showMessageSeconds", L.iGram.settingsAppearanceSeconds, appearance),
        (13, "streamerMode", L.iGram.settingsAppearanceStreamer, appearance),
        (14, "simpleQuotesAndReplies", L.iGram.settingsAppearanceSimpleReplies, appearance),
        (15, "disableAds", L.iGram.settingsCleanUpDisableAds, cleanUp),
        (16, "disableStories", L.iGram.settingsCleanUpDisableStories, cleanUp),
        (17, "localPremium", L.iGram.settingsCleanUpLocalPremium, cleanUp),
        (18, "hideSimilarChannels", L.iGram.settingsCleanUpHideSimilar, cleanUp),
        (19, "hideAllChatsFolder", L.iGram.settingsFoldersHideAllChats, folders),
        (20, "hideFolderUnreadCounters", L.iGram.settingsFoldersHideCounters, folders),
        (21, "serviceMessageTime", L.iGram.settingsAppearanceServiceTime, appearance),
        (22, "wideMessages", L.iGram.settingsAppearanceWide, appearance),
        (23, "avatarCorners", L.iGram.settingsAvatars, appearance),
        (24, "monospaceFont", L.iGram.settingsFont, appearance),
        (25, "marks", L.iGram.settingsMarks, history),
        (26, "deletedMessages", L.iGram.settingsDeletedMessages, history),
        (27, "filters", L.iGram.settingsFilters, chats),
        (28, "translationProvider", L.iGram.settingsTranslation, chats),
        (29, "confirmStickers", L.iGram.settingsConfirmStickers, chats),
        (30, "confirmVoice", L.iGram.settingsConfirmVoice, chats),
        (31, "menuItems", L.iGram.settingsMenuItems, chats),
        (32, "openPeer", L.iGram.settingsOpenPeer, tools),
        (33, "markAllRead", L.iGram.settingsMarkAllRead, tools),
        (34, "floatingSidebar", L.iGram.settingsAppearanceFloatingSidebar, appearance),
    ]
    return rows.map { row in
        let focus = row.focus
        return SettingsSearchableItem(id: .igram(row.id), title: row.title, alternate: ["IGram", "AyuGram"], icon: .igram, breadcrumbs: row.section.map { [page, $0] } ?? [], present: { context, _, present in
            present(.push, LoomScreens.controller("settings.igram", context: context, state: ["focus": .string(focus)]))
        })
    }
}
