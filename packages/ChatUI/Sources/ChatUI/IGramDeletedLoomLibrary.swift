import Cocoa
import InputDataUI
import LoomCore
import LoomTelegram
import MessageTextUtils
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramUtils

enum IGramDeletedLoomLibrary {
    static func messageId(_ args: [Value]) -> MessageId? {
        guard args.count >= 3, let peerId = args[0].asInt, let namespace = args[1].asInt, let id = args[2].asInt, peerId != 0 else {
            return nil
        }
        return MessageId(peerId: PeerId(Int64(peerId)), namespace: Int32(namespace), id: Int32(id))
    }

    static func record(_ item: IGramDeletedMessage) -> Value {
        let message = item.message
        return .record([
            "peerId": .int(Int(message.id.peerId.toInt64())),
            "namespace": .int(Int(message.id.namespace)),
            "id": .int(Int(message.id.id)),
            "chat": .string(item.chat),
            "author": .string(item.author),
            "text": .string(pullText(from: message).string as String),
            "date": .int(Int(message.timestamp)),
        ] as [String: Value])
    }

    static func make(context: any AccountContextProtocol) -> LoomLibraries {
        let libraries = LoomLibraries([LoomTelegramLibraries.igramDeleted])
        libraries.implementSource("igramDeleted.list") { args, _, update in
            let peerId = args.first?.asInt.flatMap { $0 == 0 ? nil : PeerId(Int64($0)) }
            let disposable = (IGramDeletedMessages.list(account: context.account, peerId: peerId) |> deliverOnMainQueue).start(next: { list in
                update(.record(["ready": .bool(true), "items": .list(list.map(record))] as [String: Value]))
            })
            return { disposable.dispose() }
        }
        libraries.implementAction("igramDeleted.open") { args, _ in
            guard let messageId = messageId(args) else { return }
            let focus = ChatFocusTarget(messageId: messageId, string: nil)
            ChatUIHooks.shared.navigateToChatWithFocus(context.bindings.rootNavigation(), context, .peer(messageId.peerId), focus, nil)
        }
        return libraries
    }
}
