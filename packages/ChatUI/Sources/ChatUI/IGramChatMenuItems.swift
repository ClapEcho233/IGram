import ChatHistoryModel
import Cocoa
import InputDataUI
import LocalAnimations
import Localization
import Postbox
import SwiftSignalKit
import TelegramCore
import TelegramUtils
import TGUIKit

public func chatMenuItems(for message: Message, entry: ChatHistoryEntry?, textLayout: (ChatDrawnSelectableText?, LinkType?)?, chatInteraction: ChatInteraction, useGroupIfNeeded: Bool = true, fromAdPromo: Bool = false, source: ChatMenuItemSource = .general) -> Signal<[ContextMenuItem], NoError> {
    let items = upstreamChatMenuItems(for: message, entry: entry, textLayout: textLayout, chatInteraction: chatInteraction, useGroupIfNeeded: useGroupIfNeeded, fromAdPromo: fromAdPromo, source: source)
    guard case .general = source, message.attributes.contains(where: { $0 is EditedMessageAttribute }) else {
        return items
    }
    let context = chatInteraction.interactionContext
    let messageId = message.id
    let versions = IGramEditHistory.shared.versions(account: context.account, messageId: messageId) |> take(1)
    return combineLatest(queue: .mainQueue(), items, versions)
    |> map { items, versions in
        guard !items.isEmpty, !versions.isEmpty else {
            return items
        }
        let open = ContextMenuItem(L.iGram.menuEditHistory, handler: {
            LoomScreens.open("igram.edithistory", context: context, state: [
                "peerId": .int(Int(messageId.peerId.toInt64())),
                "namespace": .int(Int(messageId.namespace)),
                "id": .int(Int(messageId.id)),
            ], presentation: .modal)
        }, itemImage: MenuAnimation.menu_edit.value)
        return items + [ContextSeparatorItem(), open]
    }
}
