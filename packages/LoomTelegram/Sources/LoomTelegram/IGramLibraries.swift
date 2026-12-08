import LoomCore

extension LoomTelegramLibraries {
    public static let igramSettings = LoomLibrary(name: "igramSettings", summary: "The IGram settings page: ghost mode, kept deleted messages and edit history, streamer mode, message seconds, simple quotes and replies, hidden ads, stories and similar channels, local Premium and folder tweaks. Stored on this Mac and applied at once.", functions: [
        LoomFunction("state", kind: .source, access: .app, summary: "Source: a record with ready, ghost (all four ghost items are off), sendReadMessages, sendReadStories, sendOnlinePackets, sendTypingStatus, sendOfflineAfterOnline, markReadAfterAction, useScheduledMessages (send as messages scheduled a few seconds ahead while ghost mode is on), alertBeforeOpeningStory (ask before a story opens while story views are sent), saveDeletedMessages, saveEditsHistory, deletedMark (the mark shown next to a deleted message's time), streamerMode, showMessageSeconds, simpleQuotesAndReplies (replies, quotes and link previews drawn without emoji patterns), disableAds, disableStories, localPremium, hideSimilarChannels (no similar channel or bot suggestions), hideAllChatsFolder (the All Chats folder tab is hidden while other folders exist) and hideFolderUnreadCounters. Updates after every change."),
        LoomFunction("toggle", ["field"], kind: .action, access: .app, summary: "Flips one boolean named as in the state record; ghost turns all four ghost items off, or on again when they are all off."),
        LoomFunction("reset", kind: .action, access: .app, summary: "Restores every IGram setting to its default."),
    ])
}

extension LoomTelegramLibraries {
    public static let igramEditHistory = LoomLibrary(name: "igramEditHistory", summary: "Earlier versions of an edited message that IGram saved on this Mac when the edit arrived.", functions: [
        LoomFunction("versions", ["peerId", "namespace", "id"], kind: .source, access: .app, summary: "Source: a record with ready, current (a record with text and date: the message as it is now, nil when it is not stored) and versions (a list, oldest first, of records with text, date (seconds since 1970 when that version was written) and replacedAt (when the next edit replaced it)). Updates when another edit is saved."),
    ])
}
