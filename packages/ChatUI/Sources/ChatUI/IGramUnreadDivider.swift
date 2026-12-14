import AppKit
import Localization
import TelegramTheme
import TGUIKit

enum IGramUnreadDivider {
    static let lineThickness: CGFloat = 1
    static let lineGap: CGFloat = 8

    static func usesServicePill(_ presentation: TelegramPresentationTheme) -> Bool {
        presentation.bubbled && presentation.chatServiceItemColor.alphaComponent < 1
    }

    static func textColor(_ presentation: TelegramPresentationTheme) -> NSColor {
        usesServicePill(presentation) ? presentation.chatServiceItemTextColor : presentation.colors.grayText
    }

    static func lineColor(_ presentation: TelegramPresentationTheme) -> NSColor {
        usesServicePill(presentation) ? presentation.chatServiceItemColor : presentation.colors.border
    }

    static func text(presentation: TelegramPresentationTheme) -> NSAttributedString {
        .initialize(string: L.messages.unreadMark, color: textColor(presentation), font: .medium(.short))
    }
}

extension ChatLoomDrawnService {
    static func igramUnread(_ item: ChatLoomUnreadRowItem, width: CGFloat, height: CGFloat) -> Self? {
        let metrics = ChatHistoryMetrics.current
        let presentation = item.presentation
        let offset = item.hasVerticalTopic ? metrics.serviceVerticalTopicOffset : 0
        let textSize = item.text.size
        let pill = CGSize(width: textSize.width + metrics.servicePillHorizontalInset * 2, height: textSize.height + metrics.servicePillVerticalInset * 2)
        let pillRect = CGRect(x: round((width - pill.width) / 2) + offset, y: round((height - pill.height) / 2), width: pill.width, height: pill.height)
        guard valid(pillRect) else { return nil }
        let textOrigin = CGPoint(x: pillRect.minX + round((pill.width - textSize.width) / 2), y: pillRect.minY + round((pill.height - textSize.height) / 2))
        let lineY = round((height - IGramUnreadDivider.lineThickness) / 2)
        let leading = CGRect(x: metrics.unreadHorizontalInset, y: lineY,
                             width: pillRect.minX - IGramUnreadDivider.lineGap - metrics.unreadHorizontalInset, height: IGramUnreadDivider.lineThickness)
        let trailing = CGRect(x: pillRect.maxX + IGramUnreadDivider.lineGap, y: lineY,
                              width: width - metrics.unreadHorizontalInset - pillRect.maxX - IGramUnreadDivider.lineGap, height: IGramUnreadDivider.lineThickness)
        let lineColor = IGramUnreadDivider.lineColor(presentation)
        var result = Self(kind: .unread, families: [])
        if valid(leading) { result.layers.append(.fill(leading, lineColor, radius: 0)) }
        if valid(trailing) { result.layers.append(.fill(trailing, lineColor, radius: 0)) }
        if IGramUnreadDivider.usesServicePill(presentation) {
            result.layers.append(.fill(pillRect, presentation.chatServiceItemColor, radius: pillRect.height / 2))
        }
        result.layers.append(.preparedText("u", item.text, textOrigin))
        return result
    }
}
