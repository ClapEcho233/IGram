import Cocoa
import InAppSettings
import LoomCore
import LoomTelegram
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramUtils

enum IGramSettingsLoomLibrary {
    static func record(_ state: IGramSettingsState) -> Value {
        let fields: [String: Value] = [
            "ready": .bool(true),
            "ghost": .bool(state.isGhostModeActive),
            "sendReadMessages": .bool(state.sendReadMessages),
            "sendReadStories": .bool(state.sendReadStories),
            "sendOnlinePackets": .bool(state.sendOnlinePackets),
            "sendTypingStatus": .bool(state.sendTypingStatus),
            "sendOfflineAfterOnline": .bool(state.sendOfflineAfterOnline),
            "markReadAfterAction": .bool(state.markReadAfterAction),
            "useScheduledMessages": .bool(state.useScheduledMessages),
            "alertBeforeOpeningStory": .bool(state.alertBeforeOpeningStory),
            "saveDeletedMessages": .bool(state.saveDeletedMessages),
            "saveEditsHistory": .bool(state.saveEditsHistory),
            "deletedMark": .string(state.deletedMark),
            "streamerMode": .bool(state.streamerMode),
            "showMessageSeconds": .bool(state.showMessageSeconds),
            "simpleQuotesAndReplies": .bool(state.simpleQuotesAndReplies),
            "disableAds": .bool(state.disableAds),
            "disableStories": .bool(state.disableStories),
            "localPremium": .bool(state.localPremium),
            "hideSimilarChannels": .bool(state.hideSimilarChannels),
            "hideAllChatsFolder": .bool(state.hideAllChatsFolder),
            "hideFolderUnreadCounters": .bool(state.hideFolderUnreadCounters),
        ]
        return .record(fields)
    }

    static func toggled(_ field: String, in state: inout IGramSettingsState) {
        switch field {
        case "ghost": state.setGhostMode(!state.isGhostModeActive)
        case "sendReadMessages": state.sendReadMessages.toggle()
        case "sendReadStories": state.sendReadStories.toggle()
        case "sendOnlinePackets": state.sendOnlinePackets.toggle()
        case "sendTypingStatus": state.sendTypingStatus.toggle()
        case "sendOfflineAfterOnline": state.sendOfflineAfterOnline.toggle()
        case "markReadAfterAction": state.markReadAfterAction.toggle()
        case "useScheduledMessages": state.useScheduledMessages.toggle()
        case "alertBeforeOpeningStory": state.alertBeforeOpeningStory.toggle()
        case "saveDeletedMessages": state.saveDeletedMessages.toggle()
        case "saveEditsHistory": state.saveEditsHistory.toggle()
        case "streamerMode": state.streamerMode.toggle()
        case "showMessageSeconds": state.showMessageSeconds.toggle()
        case "simpleQuotesAndReplies": state.simpleQuotesAndReplies.toggle()
        case "disableAds": state.disableAds.toggle()
        case "disableStories": state.disableStories.toggle()
        case "localPremium": state.localPremium.toggle()
        case "hideSimilarChannels": state.hideSimilarChannels.toggle()
        case "hideAllChatsFolder": state.hideAllChatsFolder.toggle()
        case "hideFolderUnreadCounters": state.hideFolderUnreadCounters.toggle()
        default: break
        }
    }

    static func make(context: any AccountContextProtocol) -> LoomLibraries {
        let libraries = LoomLibraries([LoomTelegramLibraries.igramSettings])
        libraries.implementSource("igramSettings.state") { _, _, update in
            let disposable = (IGramSettings.shared.signal |> deliverOnMainQueue).start(next: { state in
                update(record(state))
            })
            return { disposable.dispose() }
        }
        libraries.implementAction("igramSettings.toggle") { args, _ in
            let field = args.first?.text ?? ""
            IGramSettings.shared.update { toggled(field, in: &$0) }
        }
        libraries.implementAction("igramSettings.reset") { _, _ in
            IGramSettings.shared.reset()
        }
        return libraries
    }
}

enum IGramEditHistoryLoomLibrary {
    static func messageId(_ args: [Value]) -> MessageId? {
        guard args.count >= 3, let peerId = args[0].asInt, let namespace = args[1].asInt, let id = args[2].asInt, peerId != 0 else {
            return nil
        }
        return MessageId(peerId: PeerId(Int64(peerId)), namespace: Int32(namespace), id: Int32(id))
    }

    static func make(context: any AccountContextProtocol) -> LoomLibraries {
        let libraries = LoomLibraries([LoomTelegramLibraries.igramEditHistory])
        libraries.implementSource("igramEditHistory.versions") { args, _, update in
            guard let messageId = messageId(args) else {
                update(.record(["ready": .bool(true), "current": .null, "versions": .list([])] as [String: Value]))
                return {}
            }
            let current = context.engine.data.subscribe(TelegramEngine.EngineData.Item.Messages.Message(id: messageId))
            let versions = IGramEditHistory.shared.versions(account: context.account, messageId: messageId)
            let disposable = (combineLatest(current, versions) |> deliverOnMainQueue).start(next: { message, versions in
                var currentValue: Value = .null
                if let message {
                    var date = message.timestamp
                    for attribute in message.attributes {
                        if let attribute = attribute as? EditedMessageAttribute {
                            date = attribute.date
                        }
                    }
                    currentValue = .record(["text": .string(message.text), "date": .int(Int(date))] as [String: Value])
                }
                let list: [Value] = versions.map { version in
                    .record(["text": .string(version.text), "date": .int(Int(version.date)), "replacedAt": .int(Int(version.replacedAt))] as [String: Value])
                }
                update(.record(["ready": .bool(true), "current": currentValue, "versions": .list(list)] as [String: Value]))
            })
            return { disposable.dispose() }
        }
        return libraries
    }
}
