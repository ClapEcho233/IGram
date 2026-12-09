import Cocoa
import InAppSettings
import ObjcUtils
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TGUIKit

public enum IGramRuntime {
    private static var isInstalled = false
    private static let settingsDisposable = MetaDisposable()
    public static var checkForUpdates: ((Window, Bool) -> Void)?

    public static func install() {
        assert(Thread.isMainThread)
        guard !isInstalled else { return }
        isInstalled = true
        IGramCoreHooks.shared.setEditObserver { mediaBoxBasePath, version in
            IGramEditHistory.shared.record(mediaBoxBasePath: mediaBoxBasePath, version: version)
        }
        engineExperimentalInternalTranslationService = IGramGoogleTranslationService()
        apply(IGramSettings.shared.current)
        IGramGhostMenu.shared.install()
        settingsDisposable.set((IGramSettings.shared.signal |> deliverOnMainQueue).start(next: { state in
            apply(state)
        }))
    }

    private static func apply(_ state: IGramSettingsState) {
        IGramCoreHooks.shared.setConfiguration(.init(
            keepsRemotelyDeletedMessages: state.saveDeletedMessages,
            sendsInputActivities: state.sendTypingStatus,
            recordsEdits: state.saveEditsHistory,
            schedulesMessages: state.sendsAsScheduledMessages
        ))
        let timeStyle: DateFormatter.Style = state.showMessageSeconds ? .medium : .short
        if DateSelectorUtil.chatDateFormatter.timeStyle != timeStyle {
            DateSelectorUtil.chatDateFormatter.timeStyle = timeStyle
        }
        IGramStreamerMode.shared.update(enabled: state.streamerMode)
        let codeFont = state.monospaceFont.trimmingCharacters(in: .whitespacesAndNewlines)
        ThemeFonts.customCodeFontName = codeFont.isEmpty ? nil : codeFont
    }
}

public enum IGramInterface {
    public static var showsReplyPatterns: Bool {
        return !IGramSettings.shared.current.simpleQuotesAndReplies
    }

    public static var showsSimilarChannels: Bool {
        return !IGramSettings.shared.current.hideSimilarChannels
    }

    public static var hidesAllChatsFolder: Signal<Bool, NoError> {
        return IGramSettings.shared.signal |> map { $0.hideAllChatsFolder } |> distinctUntilChanged
    }

    public static func visibleFolders(_ tabs: [ChatListFilter], hidesAllChats: Bool, isExtra: (ChatListFilter) -> Bool) -> [ChatListFilter] {
        guard hidesAllChats, tabs.contains(where: { $0 != .allChats && !isExtra($0) }) else {
            return tabs
        }
        return tabs.filter { $0 != .allChats }
    }

    public static func storedFolderMove(from: Int, to: Int, in stored: [ChatListFilter]) -> (from: Int, to: Int) {
        let visible = visibleFolders(stored, hidesAllChats: IGramSettings.shared.current.hideAllChatsFolder, isExtra: { _ in false })
        guard visible.count != stored.count, visible.indices.contains(from), visible.indices.contains(to),
              let storedFrom = stored.firstIndex(of: visible[from]), let storedTo = stored.firstIndex(of: visible[to]) else {
            return (from, to)
        }
        return (storedFrom, storedTo)
    }
}

public enum IGramMessageMarks {
    public static func isRemotelyDeleted(_ message: Message) -> Bool {
        return message.localTags.contains(.IGramRemotelyDeleted)
    }

    public static func stampPrefix(_ message: Message) -> String {
        guard isRemotelyDeleted(message) else { return "" }
        let mark = IGramSettings.shared.current.deletedMark
        return mark.isEmpty ? "" : mark + " "
    }

    public static func stampPrefix(_ messages: [Message]) -> String {
        if let deleted = messages.first(where: isRemotelyDeleted) {
            return stampPrefix(deleted)
        }
        return ""
    }
}

public enum IGramGhost {
    public static var sendsReadMessages: Bool {
        return IGramSettings.shared.current.sendReadMessages
    }

    public static var sendsReadStories: Bool {
        return IGramSettings.shared.current.sendReadStories
    }

    public static var asksBeforeOpeningStory: Bool {
        return IGramSettings.shared.current.asksBeforeOpeningStory
    }

    public static func stopSendingStoryViews() {
        IGramSettings.shared.update { $0.sendReadStories = false }
    }

    public static var isActive: Bool {
        return IGramSettings.shared.current.isGhostModeActive
    }

    public static func toggle() {
        IGramSettings.shared.update { $0.setGhostMode(!$0.isGhostModeActive) }
    }

    public static var hidesAds: Bool {
        return IGramSettings.shared.current.disableAds
    }

    public static var hidesStories: Bool {
        return IGramSettings.shared.current.disableStories
    }

    public static func whileReadingMessages(_ install: @escaping () -> Disposable) -> Disposable {
        let installed = MetaDisposable()
        let settings = (IGramSettings.shared.signal
        |> map { $0.sendReadMessages }
        |> distinctUntilChanged
        |> deliverOnMainQueue).start(next: { sends in
            installed.set(sends ? install() : nil)
        })
        return ActionDisposable {
            settings.dispose()
            installed.dispose()
        }
    }

    public static func onlinePresence(_ allowed: Bool) -> Signal<Bool, NoError> {
        return IGramSettings.shared.signal
        |> map { allowed && $0.sendOnlinePackets }
        |> distinctUntilChanged
    }

    public static func premium(_ isPremium: Signal<Bool, NoError>) -> Signal<Bool, NoError> {
        return combineLatest(isPremium, IGramSettings.shared.signal |> map { $0.localPremium } |> distinctUntilChanged)
        |> map { $0 || $1 }
        |> distinctUntilChanged
    }

    public static func observeSentMessages(context: any AccountContextProtocol, peerId: PeerId, threadId: Int64?) -> Disposable {
        let account = context.account
        let engine = context.engine
        if IGramSettings.shared.current.hideBlockedUsers {
            IGramBlockedPeers.shared.observe(context.blockedPeersContext)
        }
        return (account.pendingMessageManager.deliveredMessageEvents(peerId: peerId)
        |> deliverOnMainQueue).start(next: { delivered in
            guard delivered.contains(where: { !$0.isPendingProcessing }) else { return }
            let settings = IGramSettings.shared.current
            if settings.sendOfflineAfterOnline || !settings.sendOnlinePackets {
                _ = igramSendOfflinePresence(account: account).start()
            }
            if !settings.sendReadMessages && settings.markReadAfterAction && threadId == nil {
                _ = engine.messages.applyMaxReadIndexInteractively(index: MessageIndex.upperBound(peerId: peerId, namespace: Namespaces.Message.Cloud)).start()
            }
        })
    }
}

private final class IGramGhostMenuItem: NSMenuItem {
    override var title: String {
        get { return L.iGram.menuGhostMode }
        set { super.title = newValue }
    }
}

final class IGramGhostMenu: NSObject {
    static let shared = IGramGhostMenu()

    private var item: NSMenuItem?
    private var launchObserver: NSObjectProtocol?
    private let stateDisposable = MetaDisposable()

    func install() {
        self.launchObserver = NotificationCenter.default.addObserver(forName: NSApplication.didFinishLaunchingNotification, object: nil, queue: .main, using: { [weak self] _ in
            self?.insert()
        })
    }

    private func insert() {
        guard self.item == nil, let menu = NSApp?.mainMenu?.item(at: 0)?.submenu else {
            return
        }
        let item = IGramGhostMenuItem(title: L.iGram.menuGhostMode, action: #selector(self.toggle(_:)), keyEquivalent: "g")
        item.keyEquivalentModifierMask = [.command, .shift]
        item.target = self
        let preferences = menu.items.firstIndex(where: { $0.action == NSSelectorFromString("preferencesAction:") })
        menu.insertItem(item, at: preferences.map { $0 + 1 } ?? min(1, menu.items.count))
        self.item = item
        self.stateDisposable.set((IGramSettings.shared.signal |> deliverOnMainQueue).start(next: { [weak self] state in
            self?.item?.state = state.isGhostModeActive ? .on : .off
        }))
    }

    @objc private func toggle(_ sender: Any?) {
        IGramGhost.toggle()
    }
}

public final class IGramStreamerMode {
    public static let shared = IGramStreamerMode()

    private static let coveredRect = CGRect(x: 0, y: 0, width: 100000, height: 100000)

    private var isEnabled = false
    private var observers: [NSObjectProtocol] = []
    private var excludedWindows: [ObjectIdentifier: WeakWindow] = [:]

    private final class WeakWindow {
        weak var window: NSWindow?
        init(_ window: NSWindow) { self.window = window }
    }

    private init() {}

    public func update(enabled: Bool) {
        assert(Thread.isMainThread)
        guard self.isEnabled != enabled else { return }
        self.isEnabled = enabled
        if enabled {
            let names: [Notification.Name] = [
                NSWindow.didBecomeKeyNotification,
                NSWindow.didBecomeMainNotification,
                NSWindow.didChangeOcclusionStateNotification,
                NSWindow.didResizeNotification,
            ]
            self.observers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main, using: { [weak self] notification in
                    if let window = notification.object as? NSWindow {
                        self?.exclude(window)
                    }
                })
            }
            for window in NSApp?.windows ?? [] {
                self.exclude(window)
            }
        } else {
            for observer in self.observers {
                NotificationCenter.default.removeObserver(observer)
            }
            self.observers.removeAll()
            for (_, reference) in self.excludedWindows {
                if let window = reference.window {
                    window.sharingType = .readOnly
                    _ = setWindowCaptureExclusion(window, .zero, false)
                }
            }
            self.excludedWindows.removeAll()
        }
    }

    private func exclude(_ window: NSWindow) {
        guard self.isEnabled, window.windowNumber > 0 else { return }
        if window.sharingType != .none {
            window.sharingType = .none
        }
        self.excludedWindows[ObjectIdentifier(window)] = WeakWindow(window)
        _ = setWindowCaptureExclusion(window, IGramStreamerMode.coveredRect, true)
    }
}

public struct IGramEditVersion: Codable, Equatable {
    public let text: String
    public let date: Int32
    public let replacedAt: Int32
}

public final class IGramEditHistory {
    public static let shared = IGramEditHistory()

    private static let maxVersionsPerMessage = 50

    private let queue = Queue(name: "org.igram.edit-history")
    private var files: [String: [String: [IGramEditVersion]]] = [:]
    private let updates = ValuePipe<String>()

    private init() {}

    private static func directory(mediaBoxBasePath: String) -> String {
        return (mediaBoxBasePath as NSString).deletingLastPathComponent + "/igram-edit-history"
    }

    private static func filePath(mediaBoxBasePath: String, peerId: PeerId) -> String {
        return directory(mediaBoxBasePath: mediaBoxBasePath) + "/\(peerId.toInt64()).json"
    }

    private static func key(_ id: MessageId) -> String {
        return "\(id.namespace):\(id.id)"
    }

    private func load(_ path: String) -> [String: [IGramEditVersion]] {
        if let cached = self.files[path] {
            return cached
        }
        let loaded = (try? Data(contentsOf: URL(fileURLWithPath: path))).flatMap { try? JSONDecoder().decode([String: [IGramEditVersion]].self, from: $0) } ?? [:]
        self.files[path] = loaded
        return loaded
    }

    func record(mediaBoxBasePath: String, version: IGramEditedMessageVersion) {
        let path = IGramEditHistory.filePath(mediaBoxBasePath: mediaBoxBasePath, peerId: version.messageId.peerId)
        let key = IGramEditHistory.key(version.messageId)
        let entry = IGramEditVersion(text: version.text, date: version.date, replacedAt: version.replacedAt)
        self.queue.async {
            var file = self.load(path)
            var versions = file[key] ?? []
            if versions.last != entry {
                versions.append(entry)
            }
            if versions.count > IGramEditHistory.maxVersionsPerMessage {
                versions.removeFirst(versions.count - IGramEditHistory.maxVersionsPerMessage)
            }
            file[key] = versions
            self.files[path] = file
            let directory = (path as NSString).deletingLastPathComponent
            try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(file) {
                try? data.write(to: URL(fileURLWithPath: path), options: .atomic)
            }
            self.updates.putNext(path + "#" + key)
        }
    }

    public func versions(account: Account, messageId: MessageId) -> Signal<[IGramEditVersion], NoError> {
        let path = IGramEditHistory.filePath(mediaBoxBasePath: account.postbox.mediaBox.basePath, peerId: messageId.peerId)
        let key = IGramEditHistory.key(messageId)
        let current: Signal<[IGramEditVersion], NoError> = Signal { subscriber in
            self.queue.async {
                subscriber.putNext(self.load(path)[key] ?? [])
                subscriber.putCompletion()
            }
            return EmptyDisposable
        }
        let changes = self.updates.signal()
        |> filter { $0 == path + "#" + key }
        |> mapToSignal { _ in current }
        return current |> then(changes)
    }
}

public extension IGramGhost {
    static func filterStories(_ stories: Signal<EngineStorySubscriptions, NoError>) -> Signal<EngineStorySubscriptions, NoError> {
        return combineLatest(stories, IGramSettings.shared.signal |> map { $0.disableStories } |> distinctUntilChanged)
        |> map { stories, hidden in
            return hidden ? EngineStorySubscriptions(accountItem: nil, items: [], hasMoreToken: nil) : stories
        }
    }
}
