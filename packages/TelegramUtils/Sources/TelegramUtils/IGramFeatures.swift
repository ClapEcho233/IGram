import Cocoa
import InAppSettings
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TGUIKit

public extension IGramMessageMarks {
    static func editedLabel(_ standard: String) -> String {
        let mark = IGramSettings.shared.current.editedMark
        return mark.isEmpty ? standard : mark
    }

    static func serviceTime(_ message: Message) -> String? {
        guard IGramSettings.shared.current.serviceMessageTime, message.timestamp > 0 else {
            return nil
        }
        return " · " + DateSelectorUtil.chatDateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(message.timestamp)))
    }
}

public extension IGramInterface {
    static let wideMessagesFactor: CGFloat = 1.6

    static func blockWidthLimit(_ standard: CGFloat) -> CGFloat {
        return IGramSettings.shared.current.wideMessages ? floor(standard * wideMessagesFactor) : standard
    }

    static func avatarCornerRadius(_ size: NSSize) -> CGFloat? {
        let corners = IGramSettings.shared.current.avatarCorners
        guard corners >= 0, corners < IGramSettingsState.circleAvatarCorners else {
            return nil
        }
        return floor(min(size.width, size.height) * CGFloat(corners) / 100)
    }
}

public enum IGramMessageFilter {
    private final class Matcher {
        let patterns: [String]
        let expressions: [NSRegularExpression]

        init(_ patterns: [String]) {
            self.patterns = patterns
            self.expressions = patterns.compactMap(IGramMessageFilter.expression)
        }

        func matches(_ text: String) -> Bool {
            let range = NSRange(location: 0, length: (text as NSString).length)
            return self.expressions.contains { $0.firstMatch(in: text, options: [], range: range) != nil }
        }
    }

    private static let lock = NSLock()
    private static var cached: Matcher?

    public static func expression(_ pattern: String) -> NSRegularExpression? {
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
            return regex
        }
        return try? NSRegularExpression(pattern: NSRegularExpression.escapedPattern(for: pattern), options: [.caseInsensitive])
    }

    public static func normalized(_ patterns: [String]) -> [String] {
        return patterns.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private static func matcher(_ patterns: [String]) -> Matcher? {
        let active = normalized(patterns)
        guard !active.isEmpty else {
            return nil
        }
        lock.lock()
        defer { lock.unlock() }
        if let cached, cached.patterns == active {
            return cached
        }
        let matcher = Matcher(active)
        cached = matcher
        return matcher
    }

    public static func matches(_ text: String, patterns: [String]) -> Bool {
        guard !text.isEmpty, let matcher = matcher(patterns) else {
            return false
        }
        return matcher.matches(text)
    }

    public static func apply(_ entries: [MessageHistoryEntry]) -> [MessageHistoryEntry] {
        let settings = IGramSettings.shared.current
        let matcher = settings.messageFiltersEnabled ? matcher(settings.messageFilters) : nil
        let blocked = settings.hideBlockedUsers ? IGramBlockedPeers.shared.current : Set<PeerId>()
        guard matcher != nil || !blocked.isEmpty else {
            return entries
        }
        return entries.filter { entry in
            let message = entry.message
            guard message.flags.contains(.Incoming) else {
                return true
            }
            if let author = message.author?.id, blocked.contains(author) {
                return false
            }
            if let matcher, !message.text.isEmpty, matcher.matches(message.text) {
                return false
            }
            return true
        }
    }
}

public final class IGramBlockedPeers {
    public static let shared = IGramBlockedPeers()

    private let lock = NSLock()
    private var peers = Set<PeerId>()
    private weak var source: BlockedPeersContext?
    private let disposable = MetaDisposable()

    private init() {}

    public var current: Set<PeerId> {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.peers
    }

    public func observe(_ context: BlockedPeersContext) {
        assert(Thread.isMainThread)
        guard self.source !== context else {
            return
        }
        self.source = context
        self.disposable.set((context.state |> deliverOnMainQueue).start(next: { [weak self, weak context] state in
            guard let self else {
                return
            }
            let ids = Set(state.peers.map { $0.peerId })
            self.lock.lock()
            self.peers = ids
            self.lock.unlock()
            if state.canLoadMore, !state.isLoadingMore {
                context?.loadMore()
            }
        }))
    }
}

public struct IGramDeletedMessage {
    public let message: Message
    public let chat: String
    public let author: String
}

public enum IGramDeletedMessages {
    public static let limit = 500

    public static func list(account: Account, peerId: PeerId?) -> Signal<[IGramDeletedMessage], NoError> {
        return account.postbox.transaction { transaction -> [IGramDeletedMessage] in
            var result: [IGramDeletedMessage] = []
            for id in transaction.getMessageIdsWithLocalTag(.IGramRemotelyDeleted) {
                if let peerId, id.peerId != peerId {
                    continue
                }
                guard let message = transaction.getMessage(id) else {
                    continue
                }
                let chat = transaction.getPeer(id.peerId)?.displayTitle ?? ""
                let author = message.author?.displayTitle ?? ""
                result.append(IGramDeletedMessage(message: message, chat: chat, author: author))
            }
            result.sort { $0.message.timestamp > $1.message.timestamp }
            return Array(result.prefix(IGramDeletedMessages.limit))
        }
    }
}

public enum IGramStickerPack {
    public static func ownerId(setId: Int64) -> Int64 {
        var owner = setId >> 32
        if (setId >> 24) & 0xff != 0 {
            owner += 0x100000000
        }
        return owner
    }

    public static func setId(_ message: Message) -> Int64? {
        for media in message.media {
            guard let file = media as? TelegramMediaFile else {
                continue
            }
            for attribute in file.attributes {
                switch attribute {
                case let .Sticker(_, packReference, _):
                    if case let .id(id, _)? = packReference {
                        return id
                    }
                case let .CustomEmoji(_, _, _, packReference):
                    if case let .id(id, _)? = packReference {
                        return id
                    }
                default:
                    break
                }
            }
        }
        return nil
    }
}

public enum IGramTranslator {
    public static var usesLocalService: Bool {
        return IGramSettings.shared.current.usesGoogleTranslation
    }

    public static var sourceLanguage: String? {
        return usesLocalService ? IGramGoogleTranslate.automaticLanguage : nil
    }

    public static func translate(engine: TelegramEngine, text: String, toLang: String, entities: [MessageTextEntity] = [], tone: TranslationTone = .neutral, messageId: EngineMessage.Id? = nil) -> Signal<(String, [MessageTextEntity])?, TranslationError> {
        guard usesLocalService else {
            return engine.messages.translate(text: text, toLang: toLang, entities: entities, tone: tone, messageId: messageId)
        }
        return IGramGoogleTranslate.text(text, from: IGramGoogleTranslate.automaticLanguage, to: toLang)
        |> castError(TranslationError.self)
        |> mapToSignal { translated -> Signal<(String, [MessageTextEntity])?, TranslationError> in
            guard let translated else {
                return .fail(.generic)
            }
            return .single((translated, []))
        }
    }
}

final class IGramGoogleTranslationService: ExperimentalInternalTranslationService {
    func translate(texts: [AnyHashable: String], fromLang: String, toLang: String) -> Signal<[AnyHashable: String]?, NoError> {
        let requests: [Signal<(AnyHashable, String?), NoError>] = texts.map { element in
            let key = element.key
            return IGramGoogleTranslate.text(element.value, from: fromLang, to: toLang) |> map { (key, $0) }
        }
        guard !requests.isEmpty else {
            return .single([:])
        }
        return combineLatest(requests)
        |> map { results -> [AnyHashable: String]? in
            var translated: [AnyHashable: String] = [:]
            for (key, value) in results {
                if let value {
                    translated[key] = value
                }
            }
            return translated
        }
    }
}

public enum IGramGoogleTranslate {
    public static let automaticLanguage = "auto"
    static let maxResponseSize = 1 << 20
    private static let endpoint = "https://translate.googleapis.com/translate_a/single"
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    public static func languageCode(_ code: String) -> String {
        let lower = code.lowercased().replacingOccurrences(of: "_", with: "-")
        switch lower {
        case "":
            return automaticLanguage
        case "zh", "zh-hans", "zh-cn", "zh-sg", "zh-hans-cn":
            return "zh-CN"
        case "zh-hant", "zh-tw", "zh-hk", "zh-mo", "zh-hant-tw":
            return "zh-TW"
        default:
            return lower
        }
    }

    public static func encoded(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }

    public static func parse(_ data: Data) -> String? {
        guard data.count <= maxResponseSize,
              let root = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [Any],
              let sentences = root.first as? [Any] else {
            return nil
        }
        var result = ""
        for sentence in sentences {
            if let parts = sentence as? [Any], let text = parts.first as? String {
                result += text
            }
        }
        return result.isEmpty ? nil : result
    }

    public static func text(_ text: String, from: String, to: String) -> Signal<String?, NoError> {
        return Signal { subscriber in
            let query = "client=gtx&dt=t&ie=UTF-8&oe=UTF-8&sl=\(encoded(languageCode(from)))&tl=\(encoded(languageCode(to)))&q=\(encoded(text))"
            guard !text.isEmpty, let url = URL(string: endpoint + "?" + query) else {
                subscriber.putNext(nil)
                subscriber.putCompletion()
                return EmptyDisposable
            }
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 20
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            let task = URLSession.shared.dataTask(with: request) { data, response, _ in
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                subscriber.putNext(status == 200 ? data.flatMap(parse) : nil)
                subscriber.putCompletion()
            }
            task.resume()
            return ActionDisposable {
                task.cancel()
            }
        }
    }
}
