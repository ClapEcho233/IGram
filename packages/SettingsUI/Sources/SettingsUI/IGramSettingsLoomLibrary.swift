import AlertsUI
import Cocoa
import HiddenChatHooks
import InAppSettings
import InputDataUI
import Localization
import LoomCore
import LoomTelegram
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramUtils
import TGUIKit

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
            "editedMark": .string(state.editedMark),
            "messageFiltersEnabled": .bool(state.messageFiltersEnabled),
            "messageFilters": .list(state.messageFilters.map { Value.string($0) }),
            "hideBlockedUsers": .bool(state.hideBlockedUsers),
            "translationProvider": .string(state.translationProvider),
            "confirmStickers": .bool(state.confirmStickers),
            "confirmVoice": .bool(state.confirmVoice),
            "hiddenMenuItems": .list(state.hiddenMenuItems.map { Value.string($0) }),
            "monospaceFont": .string(state.monospaceFont),
            "wideMessages": .bool(state.wideMessages),
            "floatingSidebar": .bool(state.floatingSidebar),
            "avatarCorners": .int(state.avatarCorners),
            "serviceMessageTime": .bool(state.serviceMessageTime),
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
        case "messageFiltersEnabled": state.messageFiltersEnabled.toggle()
        case "hideBlockedUsers": state.hideBlockedUsers.toggle()
        case "confirmStickers": state.confirmStickers.toggle()
        case "confirmVoice": state.confirmVoice.toggle()
        case "wideMessages": state.wideMessages.toggle()
        case "floatingSidebar": state.floatingSidebar.toggle()
        case "serviceMessageTime": state.serviceMessageTime.toggle()
        default: break
        }
    }

    static let markLimit = 16
    static let fontNameLimit = 64

    static func setText(_ field: String, _ value: String, in state: inout IGramSettingsState) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        switch field {
        case "deletedMark": state.deletedMark = String(trimmed.prefix(markLimit))
        case "editedMark": state.editedMark = String(trimmed.prefix(markLimit))
        case "monospaceFont": state.monospaceFont = String(trimmed.prefix(fontNameLimit))
        default: break
        }
    }

    static func addFilter(_ pattern: String, in state: inout IGramSettingsState) {
        let trimmed = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !state.messageFilters.contains(trimmed), state.messageFilters.count < IGramSettingsState.maxMessageFilters else {
            return
        }
        state.messageFilters.append(trimmed)
    }

    static func toggleMenuItem(_ key: String, in state: inout IGramSettingsState) {
        if let index = state.hiddenMenuItems.firstIndex(of: key) {
            state.hiddenMenuItems.remove(at: index)
        } else if !key.isEmpty {
            state.hiddenMenuItems.append(key)
        }
    }

    static func peerIdCandidates(_ text: String) -> [PeerId] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int64(trimmed), value != 0, value != Int64.min else {
            return []
        }
        func make(_ namespace: PeerId.Namespace, _ id: Int64) -> PeerId {
            return PeerId(namespace: namespace, id: PeerId.Id._internalFromInt64Value(id))
        }
        if value > 0 {
            return [make(Namespaces.Peer.CloudUser, value), make(Namespaces.Peer.CloudChannel, value), make(Namespaces.Peer.CloudGroup, value)]
        }
        if value < -1_000_000_000_000 {
            return [make(Namespaces.Peer.CloudChannel, -value - 1_000_000_000_000)]
        }
        return [make(Namespaces.Peer.CloudGroup, -value)]
    }

    static func markAllRead(context: any AccountContextProtocol) {
        let hiddenPeerIds = FeatureHiddenChatsHooks.context(for: context.account).current.hiddenPeerIds
        let predicate: ChatListFilterPredicate? = hiddenPeerIds.isEmpty ? nil : ChatListFilterPredicate(includePeerIds: [], excludePeerIds: hiddenPeerIds, pinnedPeerIds: [], messageCounterKind: nil, includeAdditionalPeerGroupIds: [], include: { _, _, _, _, _ in true })
        _ = context.engine.messages.markAllChatsAsReadInteractively(items: [(.root, predicate), (.archive, predicate)]).start()
    }

    static func openPeer(_ text: String, context: any AccountContextProtocol, navigation: NavigationViewController) {
        let candidates = peerIdCandidates(text)
        guard !candidates.isEmpty else {
            alert(for: context.window, info: L.iGram.openPeerInvalid)
            return
        }
        let lookups = candidates.map { peerId in
            context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId)) |> map { peer in peer.map { _ in peerId } }
        }
        _ = (combineLatest(lookups) |> deliverOnMainQueue).start(next: { found in
            if let peerId = found.compactMap({ $0 }).first {
                AppActions.perform(.blockedPeersOpenPeerInfo, context, (navigation, peerId))
            } else {
                alert(for: context.window, info: L.iGram.openPeerNotFound)
            }
        })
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
        libraries.implementAction("igramSettings.setText") { args, _ in
            guard args.count >= 2 else { return }
            let field = args[0].text
            let value = args[1].text
            IGramSettings.shared.update { setText(field, value, in: &$0) }
        }
        libraries.implementAction("igramSettings.setTranslationProvider") { args, _ in
            let provider = args.first?.text ?? ""
            guard provider == IGramSettingsState.telegramTranslation || provider == IGramSettingsState.googleTranslation else { return }
            IGramSettings.shared.update { $0.translationProvider = provider }
        }
        libraries.implementAction("igramSettings.setAvatarCorners") { args, _ in
            guard let percent = args.first?.asInt else { return }
            IGramSettings.shared.update { $0.avatarCorners = max(0, min(IGramSettingsState.circleAvatarCorners, percent)) }
        }
        libraries.implementAction("igramSettings.addFilter") { args, _ in
            let pattern = args.first?.text ?? ""
            IGramSettings.shared.update { addFilter(pattern, in: &$0) }
        }
        libraries.implementAction("igramSettings.removeFilter") { args, _ in
            guard let index = args.first?.asInt else { return }
            IGramSettings.shared.update { state in
                if state.messageFilters.indices.contains(index) {
                    state.messageFilters.remove(at: index)
                }
            }
        }
        libraries.implementAction("igramSettings.toggleMenuItem") { args, _ in
            let key = args.first?.text ?? ""
            IGramSettings.shared.update { toggleMenuItem(key, in: &$0) }
        }
        libraries.implementAction("igramSettings.markAllRead") { _, _ in
            markAllRead(context: context)
        }
        libraries.implementAction("igramSettings.openPeer") { args, call in
            let navigation = (call.origin as? NSView).flatMap { LoomScreenController.owner(of: $0) }?.navigationController ?? context.bindings.rootNavigation()
            openPeer(args.first?.text ?? "", context: context, navigation: navigation)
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
