import AlertsUI
import ChatHistoryModel
import Cocoa
import HostedRows
import InAppSettings
import InputDataUI
import LocalAnimations
import Localization
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramMediaUtils
import TelegramTheme
import TelegramUtils
import TGUIKit

public func chatMenuItems(for message: Message, entry: ChatHistoryEntry?, textLayout: (ChatDrawnSelectableText?, LinkType?)?, chatInteraction: ChatInteraction, useGroupIfNeeded: Bool = true, fromAdPromo: Bool = false, source: ChatMenuItemSource = .general) -> Signal<[ContextMenuItem], NoError> {
    let items = upstreamChatMenuItems(for: message, entry: entry, textLayout: textLayout, chatInteraction: chatInteraction, useGroupIfNeeded: useGroupIfNeeded, fromAdPromo: fromAdPromo, source: source)
    guard case .general = source else {
        return items
    }
    let context = chatInteraction.interactionContext
    let messageId = message.id
    let versions: Signal<[IGramEditVersion], NoError>
    if message.attributes.contains(where: { $0 is EditedMessageAttribute }) {
        versions = IGramEditHistory.shared.versions(account: context.account, messageId: messageId) |> take(1)
    } else {
        versions = .single([])
    }
    return combineLatest(queue: .mainQueue(), items, versions)
    |> map { items, versions in
        guard !items.isEmpty else {
            return items
        }
        var extra: [ContextMenuItem] = []
        if !versions.isEmpty {
            extra.append(ContextMenuItem(L.iGram.menuEditHistory, handler: {
                LoomScreens.open("igram.edithistory", context: context, state: [
                    "peerId": .int(Int(messageId.peerId.toInt64())),
                    "namespace": .int(Int(messageId.namespace)),
                    "id": .int(Int(messageId.id)),
                ], presentation: .modal)
            }, itemImage: MenuAnimation.menu_edit.value))
        }
        extra.append(contentsOf: IGramMessageMenu.extraItems(message, chatInteraction: chatInteraction))
        let visible = IGramMessageMenu.visible(items)
        guard !extra.isEmpty else {
            return visible
        }
        return visible + [ContextSeparatorItem()] + extra
    }
}

enum IGramMessageMenu {
    static let keys: [String] = ["reply", "quote", "copy", "copyLink", "translate", "forward", "pin", "select", "edit", "save", "report", "delete"]

    static func titles(_ key: String) -> [String] {
        switch key {
        case "reply": return [L.message.contextReply1, L.chatMenu.replyToOption]
        case "quote": return [L.chat.messageContextQuote]
        case "copy": return [L.chat.contextCopyText, L.chat.copySelectedText, L.context.copy]
        case "copyLink": return [L.messageContext.copyMessageLink1]
        case "translate": return [L.chat.contextTranslate]
        case "forward": return [L.message.contextForward]
        case "pin": return [L.message.contextPin, L.message.contextUnpin]
        case "select": return [L.message.contextSelect]
        case "edit": return [L.message.contextEdit]
        case "save": return [L.chat.contextSaveMedia, L.message.contextSaveGif, L.gallery.contextSaveVideo]
        case "report": return [L.message.contextReport]
        case "delete": return [L.message.contextDelete]
        default: return []
        }
    }

    static func visible(_ items: [ContextMenuItem]) -> [ContextMenuItem] {
        let hidden = IGramSettings.shared.current.hiddenMenuItems
        guard !hidden.isEmpty else {
            return items
        }
        let hiddenTitles = Set(hidden.flatMap(titles))
        var result: [ContextMenuItem] = []
        for item in items {
            if item is ContextSeparatorItem {
                if let last = result.last, !(last is ContextSeparatorItem) {
                    result.append(item)
                }
            } else if !hiddenTitles.contains(item.title) {
                result.append(item)
            }
        }
        while let last = result.last, last is ContextSeparatorItem {
            result.removeLast()
        }
        return result
    }

    static func callbackText(_ data: MemoryBuffer) -> String {
        let bytes = data.makeData()
        if let text = String(data: bytes, encoding: .utf8), !text.isEmpty {
            return text
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func extraItems(_ message: Message, chatInteraction: ChatInteraction) -> [ContextMenuItem] {
        let context = chatInteraction.interactionContext
        var items: [ContextMenuItem] = []
        if !chatInteraction.isLogInteraction {
            let messageId = message.id
            items.append(ContextMenuItem(L.iGram.menuMessageShot, handler: { [weak chatInteraction] in
                chatInteraction?.igramMessageShot(messageId)
            }, itemImage: MenuAnimation.menu_camera.value))
        }
        if let markup = message.attributes.compactMap({ $0 as? ReplyMarkupMessageAttribute }).first {
            var callbacks: [(title: String, data: String)] = []
            for row in markup.rows {
                for button in row.buttons {
                    if case let .callback(_, data) = button.action {
                        callbacks.append((title: button.title, data: callbackText(data)))
                    }
                }
            }
            if !callbacks.isEmpty {
                let item = ContextMenuItem(L.iGram.menuCallbackData, itemImage: MenuAnimation.menu_copy.value)
                let submenu = ContextMenu()
                for callback in callbacks {
                    let data = callback.data
                    submenu.addItem(ContextMenuItem(callback.title + ": " + data, handler: {
                        copyToClipboard(data)
                        showModalText(for: context.window, text: L.context.alertCopied)
                    }))
                }
                item.submenu = submenu
                items.append(item)
            }
        }
        if let setId = IGramStickerPack.setId(message) {
            let ownerId = IGramStickerPack.ownerId(setId: setId)
            items.append(ContextMenuItem(L.iGram.menuPackAuthor("\(ownerId)"), handler: {
                IGramProfiles.open(userId: ownerId, context: context)
            }, itemImage: MenuAnimation.menu_open_profile.value))
        }
        return items
    }
}

enum IGramProfiles {
    static func open(userId: Int64, context: any AccountContextProtocol) {
        let peerId = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(userId))
        _ = (context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId)) |> deliverOnMainQueue).start(next: { peer in
            if peer != nil {
                ChatUIHooks.shared.pushPeerInfo(context.bindings.rootNavigation(), context, peerId, nil, nil, nil, nil)
            } else {
                copyToClipboard("\(userId)")
                showModalText(for: context.window, text: L.iGram.packAuthorCopied)
            }
        })
    }
}

enum IGramSendConfirm {
    static func file(_ file: TelegramMediaFile, window: Window, send: @escaping () -> Void) {
        guard IGramSettings.shared.current.confirmStickers else {
            send()
            return
        }
        let text: String
        if file.isSticker || file.isAnimatedSticker || file.isVideoSticker {
            text = L.iGram.confirmSticker
        } else if file.isAnimated {
            text = L.iGram.confirmGif
        } else {
            send()
            return
        }
        verifyAlert(for: window, information: text, ok: L.iGram.confirmSend, successHandler: { _ in
            send()
        })
    }

    static func media(_ media: [MediaSenderContainer], window: Window, cancel: @escaping () -> Void, send: @escaping () -> Void) {
        guard IGramSettings.shared.current.confirmVoice, media.contains(where: { $0 is VoiceSenderContainer }) else {
            send()
            return
        }
        verifyAlert(for: window, information: L.iGram.confirmVoice, ok: L.iGram.confirmSend, successHandler: { _ in
            send()
        }, cancelHandler: cancel)
    }
}

enum IGramMessageShot {
    static func render(_ view: NSView, background: NSColor) -> NSImage? {
        guard let layer = view.layer else {
            return nil
        }
        let size = view.bounds.size
        guard size.width >= 1, size.height >= 1 else {
            return nil
        }
        let scale = max(view.window?.backingScaleFactor ?? 2, 1)
        let width = Int(ceil(size.width * scale))
        let height = Int(ceil(size.height * scale))
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo) else {
            return nil
        }
        context.setFillColor(background.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        if layer.isGeometryFlipped {
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
        }
        layer.render(in: context)
        guard let image = context.makeImage() else {
            return nil
        }
        return NSImage(cgImage: image, size: size)
    }

    static func copy(_ image: NSImage) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
    }
}

extension ChatController {
    func igramMessageShot(_ messageId: MessageId) {
        let history = self.genericView.history
        var target: HostedRowItem?
        history.enumerateItems(with: { item in
            guard let row = item as? ChatHistoryMessageRow else {
                return true
            }
            if row.message?.id == messageId || row.messages.contains(where: { $0.id == messageId }) {
                target = item
                return false
            }
            return true
        })
        guard let target, let index = history.index(of: target),
              let view = history.viewNecessary(at: index, makeIfNecessary: true),
              let image = IGramMessageShot.render(view, background: theme.colors.chatBackground) else {
            NSSound.beep()
            return
        }
        IGramMessageShot.copy(image)
        showModalText(for: self.context.window, text: L.iGram.messageShotCopied)
    }

    func igramChatHeaderItems(_ items: [ContextMenuItem], peerId: PeerId) -> [ContextMenuItem] {
        let context = self.context
        let chatInteraction = self.chatInteraction
        var extra: [ContextMenuItem] = []
        extra.append(ContextMenuItem(L.iGram.menuJumpToBeginning, handler: { [weak chatInteraction] in
            chatInteraction?.jumpToDate(Date(timeIntervalSince1970: 1))
        }, itemImage: MenuAnimation.menu_sort_up.value))
        if IGramSettings.shared.current.saveDeletedMessages {
            extra.append(ContextMenuItem(L.iGram.menuDeletedMessages, handler: {
                LoomScreens.open("igram.deleted", context: context, state: ["peerId": .int(Int(peerId.toInt64()))], presentation: .modal)
            }, itemImage: MenuAnimation.menu_clear_history.value))
        }
        return items + (items.isEmpty ? [] : [ContextSeparatorItem()]) + extra
    }
}
