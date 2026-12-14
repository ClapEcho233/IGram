import AppKit
import Localization
import TelegramTheme
import TGUIKit

enum IGramUnreadDivider {
    static let lineThickness: CGFloat = 2
    static let lineGap: CGFloat = 8

    static func color(_ presentation: TelegramPresentationTheme) -> NSColor {
        presentation.colors.accent
    }

    static func text(presentation: TelegramPresentationTheme) -> NSAttributedString {
        .initialize(string: L.messages.unreadMark, color: color(presentation), font: .medium(.short))
    }
}

extension ChatLoomDrawnService {
    static func igramUnread(_ item: ChatLoomUnreadRowItem, width: CGFloat, height: CGFloat) -> Self? {
        let metrics = ChatHistoryMetrics.current
        let offset = item.hasVerticalTopic ? metrics.serviceVerticalTopicOffset : 0
        let textSize = item.text.size
        let textRect = CGRect(x: round((width - textSize.width) / 2) + offset, y: round((height - textSize.height) / 2), width: textSize.width, height: textSize.height)
        guard valid(textRect) else { return nil }
        let thickness = IGramUnreadDivider.lineThickness
        let gap = IGramUnreadDivider.lineGap
        let lineY = round((height - thickness) / 2)
        let leading = CGRect(x: metrics.unreadHorizontalInset, y: lineY,
                             width: textRect.minX - gap - metrics.unreadHorizontalInset, height: thickness)
        let trailing = CGRect(x: textRect.maxX + gap, y: lineY,
                              width: width - metrics.unreadHorizontalInset - textRect.maxX - gap, height: thickness)
        let color = IGramUnreadDivider.color(item.presentation)
        var result = Self(kind: .unread, families: [])
        if valid(leading) { result.layers.append(.fill(leading, color, radius: thickness / 2)) }
        if valid(trailing) { result.layers.append(.fill(trailing, color, radius: thickness / 2)) }
        result.layers.append(.preparedText("u", item.text, textRect.origin))
        return result
    }
}
