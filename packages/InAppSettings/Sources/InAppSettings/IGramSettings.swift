import Foundation
import SwiftSignalKit

public struct IGramSettingsState: Codable, Equatable {
    public var sendReadMessages: Bool = true
    public var sendReadStories: Bool = true
    public var sendOnlinePackets: Bool = true
    public var sendTypingStatus: Bool = true
    public var sendOfflineAfterOnline: Bool = false
    public var markReadAfterAction: Bool = true
    public var useScheduledMessages: Bool = false
    public var alertBeforeOpeningStory: Bool = false
    public var saveDeletedMessages: Bool = true
    public var saveEditsHistory: Bool = true
    public var deletedMark: String = IGramSettingsState.defaultDeletedMark
    public var streamerMode: Bool = false
    public var showMessageSeconds: Bool = false
    public var simpleQuotesAndReplies: Bool = false
    public var disableAds: Bool = true
    public var disableStories: Bool = false
    public var localPremium: Bool = false
    public var hideSimilarChannels: Bool = false
    public var hideAllChatsFolder: Bool = false
    public var hideFolderUnreadCounters: Bool = false

    public static let defaultDeletedMark = "🧹"

    public init() {}

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = IGramSettingsState()
        func value<T: Decodable>(_ key: CodingKeys, _ standard: T) -> T {
            return (try? container.decodeIfPresent(T.self, forKey: key)) ?? standard
        }
        self.sendReadMessages = value(.sendReadMessages, fallback.sendReadMessages)
        self.sendReadStories = value(.sendReadStories, fallback.sendReadStories)
        self.sendOnlinePackets = value(.sendOnlinePackets, fallback.sendOnlinePackets)
        self.sendTypingStatus = value(.sendTypingStatus, fallback.sendTypingStatus)
        self.sendOfflineAfterOnline = value(.sendOfflineAfterOnline, fallback.sendOfflineAfterOnline)
        self.markReadAfterAction = value(.markReadAfterAction, fallback.markReadAfterAction)
        self.useScheduledMessages = value(.useScheduledMessages, fallback.useScheduledMessages)
        self.alertBeforeOpeningStory = value(.alertBeforeOpeningStory, fallback.alertBeforeOpeningStory)
        self.saveDeletedMessages = value(.saveDeletedMessages, fallback.saveDeletedMessages)
        self.saveEditsHistory = value(.saveEditsHistory, fallback.saveEditsHistory)
        self.deletedMark = value(.deletedMark, fallback.deletedMark)
        self.streamerMode = value(.streamerMode, fallback.streamerMode)
        self.showMessageSeconds = value(.showMessageSeconds, fallback.showMessageSeconds)
        self.simpleQuotesAndReplies = value(.simpleQuotesAndReplies, fallback.simpleQuotesAndReplies)
        self.disableAds = value(.disableAds, fallback.disableAds)
        self.disableStories = value(.disableStories, fallback.disableStories)
        self.localPremium = value(.localPremium, fallback.localPremium)
        self.hideSimilarChannels = value(.hideSimilarChannels, fallback.hideSimilarChannels)
        self.hideAllChatsFolder = value(.hideAllChatsFolder, fallback.hideAllChatsFolder)
        self.hideFolderUnreadCounters = value(.hideFolderUnreadCounters, fallback.hideFolderUnreadCounters)
    }

    public var isGhostModeActive: Bool {
        return !self.sendReadMessages && !self.sendReadStories && !self.sendOnlinePackets && !self.sendTypingStatus
    }

    public var sendsAsScheduledMessages: Bool {
        return self.useScheduledMessages && self.isGhostModeActive
    }

    public var asksBeforeOpeningStory: Bool {
        return self.alertBeforeOpeningStory && self.sendReadStories
    }

    public var isGhostModePartial: Bool {
        return !self.isGhostModeActive && (!self.sendReadMessages || !self.sendReadStories || !self.sendOnlinePackets || !self.sendTypingStatus)
    }

    public mutating func setGhostMode(_ active: Bool) {
        self.sendReadMessages = !active
        self.sendReadStories = !active
        self.sendOnlinePackets = !active
        self.sendTypingStatus = !active
    }
}

public final class IGramSettings {
    public static let shared = IGramSettings()

    private static let storageKey = "igram.settings.v1"

    private let lock = NSLock()
    private var state: IGramSettingsState
    private let statePromise: ValuePromise<IGramSettingsState>

    private init() {
        let stored = UserDefaults.standard.data(forKey: IGramSettings.storageKey).flatMap { try? JSONDecoder().decode(IGramSettingsState.self, from: $0) }
        let initial = stored ?? IGramSettingsState()
        self.state = initial
        self.statePromise = ValuePromise(initial, ignoreRepeated: true)
    }

    public var current: IGramSettingsState {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.state
    }

    public var signal: Signal<IGramSettingsState, NoError> {
        return self.statePromise.get()
    }

    public func update(_ f: (inout IGramSettingsState) -> Void) {
        self.lock.lock()
        var updated = self.state
        f(&updated)
        let changed = updated != self.state
        self.state = updated
        self.lock.unlock()
        guard changed else { return }
        if let data = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(data, forKey: IGramSettings.storageKey)
        }
        self.statePromise.set(updated)
    }

    public func reset() {
        self.update { $0 = IGramSettingsState() }
    }
}
