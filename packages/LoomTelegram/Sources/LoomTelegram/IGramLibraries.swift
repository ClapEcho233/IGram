import LoomCore

extension LoomTelegramLibraries {
    public static let igramSettings = LoomLibrary(name: "igramSettings", summary: "The IGram settings page: ghost mode, kept deleted messages and edit history, custom marks, message filters, translation, send confirmations, message menu items, appearance tweaks, hidden ads, stories and similar channels, local Premium, folder tweaks and tools. Stored on this Mac and applied at once.", functions: [
        LoomFunction("state", kind: .source, access: .app, summary: "Source: a record with ready, ghost (all four ghost items are off), sendReadMessages, sendReadStories, sendOnlinePackets, sendTypingStatus, sendOfflineAfterOnline, markReadAfterAction, useScheduledMessages (send as messages scheduled a few seconds ahead while ghost mode is on), alertBeforeOpeningStory (ask before a story opens while story views are sent), saveDeletedMessages, saveEditsHistory, deletedMark (the mark shown next to a deleted message's time), editedMark (replaces the edited label; empty keeps Telegram's), streamerMode, showMessageSeconds, simpleQuotesAndReplies (replies, quotes and link previews drawn without emoji patterns), serviceMessageTime (service messages end with their time), wideMessages (bubbles may grow wider), avatarCorners (corner radius as a percent of the avatar size; 50 is a circle), monospaceFont (the font name for code; empty keeps the system one), messageFiltersEnabled, messageFilters (the list of filter patterns as strings), hideBlockedUsers, translationProvider (telegram or google), confirmStickers (ask before sending stickers and GIFs), confirmVoice (ask before sending voice messages), hiddenMenuItems (the list of message menu item keys that are hidden), disableAds, disableStories, localPremium, hideSimilarChannels, hideAllChatsFolder (the All Chats folder tab is hidden while other folders exist) and hideFolderUnreadCounters. Updates after every change."),
        LoomFunction("toggle", ["field"], kind: .action, access: .app, summary: "Flips one boolean named as in the state record; ghost turns all four ghost items off, or on again when they are all off."),
        LoomFunction("setText", ["field", "value"], parameterTypes: ["string", "string"], kind: .action, access: .app, summary: "Stores a text setting: deletedMark, editedMark or monospaceFont. Leading and trailing spaces are dropped; deletedMark and editedMark keep at most 16 characters and monospaceFont at most 64."),
        LoomFunction("setTranslationProvider", ["provider"], parameterTypes: ["string"], kind: .action, access: .app, summary: "Chooses who translates messages: telegram or google. Other values are ignored."),
        LoomFunction("setAvatarCorners", ["percent"], parameterTypes: ["int"], kind: .action, access: .app, summary: "Sets the avatar corner radius as a percent of the avatar size, clamped to 0...50 (50 is a circle)."),
        LoomFunction("addFilter", ["pattern"], parameterTypes: ["string"], kind: .action, access: .app, summary: "Adds a message filter: a regular expression matched without case against incoming message text, or the literal text when it is not a valid expression. Empty and repeated patterns are ignored; at most 100 are kept."),
        LoomFunction("removeFilter", ["index"], parameterTypes: ["int"], kind: .action, access: .app, summary: "Removes the message filter at the zero-based index of messageFilters."),
        LoomFunction("toggleMenuItem", ["key"], parameterTypes: ["string"], kind: .action, access: .app, summary: "Hides the message menu item with this key, or shows it again: reply, quote, copy, copyLink, translate, forward, pin, select, edit, save, report or delete."),
        LoomFunction("markAllRead", kind: .action, access: .app, summary: "Marks every chat in the main list and the archive as read, except hidden chats. Ask first with ui.confirm."),
        LoomFunction("openPeer", ["id"], parameterTypes: ["string"], kind: .action, access: .app, summary: "Opens the profile of the user, group or channel with this numeric id (a channel id may start with -100). Shows an alert when the id is not valid or the chat isn't known on this Mac."),
        LoomFunction("reset", kind: .action, access: .app, summary: "Restores every IGram setting to its default."),
    ])
}

extension LoomTelegramLibraries {
    public static let igramEditHistory = LoomLibrary(name: "igramEditHistory", summary: "Earlier versions of an edited message that IGram saved on this Mac when the edit arrived.", functions: [
        LoomFunction("versions", ["peerId", "namespace", "id"], kind: .source, access: .app, summary: "Source: a record with ready, current (a record with text and date: the message as it is now, nil when it is not stored) and versions (a list, oldest first, of records with text, date (seconds since 1970 when that version was written) and replacedAt (when the next edit replaced it)). Updates when another edit is saved."),
    ])
}

extension LoomTelegramLibraries {
    public static let igramDeleted = LoomLibrary(name: "igramDeleted", summary: "Messages that others deleted and IGram kept on this Mac.", functions: [
        LoomFunction("list", ["peerId"], kind: .source, access: .app, summary: "Source: a record with ready and items, newest first and at most 500, each a record with peerId, namespace, id, chat (the chat's title), author (the sender's name, empty when unknown), text (the message text or a short media description) and date (seconds since 1970). peerId 0 lists every chat."),
        LoomFunction("open", ["peerId", "namespace", "id"], kind: .action, access: .app, summary: "Opens the chat at the kept message."),
    ])
}
