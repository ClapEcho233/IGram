import XCTest
@testable import LoomCompiler
@testable import LoomCore
import LoomTelegram

final class IGramSettingsFlowTests: XCTestCase {
    private func source(_ name: String, package: String = "SettingsUI") throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent("\(package)/Sources/\(package)/Loom/\(name).loom"), encoding: .utf8)
    }

    private func elements(_ runtime: LoomRuntime, _ match: (Element) -> Bool) -> [Element] {
        _ = runtime.flush()
        var out: [Element] = []
        func visit(_ e: Element) { if match(e) { out.append(e) }; e.children.forEach(visit) }
        visit(runtime.root)
        return out
    }

    private func ids(_ runtime: LoomRuntime) -> [String] {
        elements(runtime, { !$0.style.id.isEmpty }).map { $0.style.id }
    }

    private func texts(_ runtime: LoomRuntime) -> [String] {
        elements(runtime, { !$0.style.text.isEmpty }).map { $0.style.text }
    }

    private func tap(_ runtime: LoomRuntime, _ id: String) throws {
        let row = try XCTUnwrap(elements(runtime, { $0.style.id == id }).first, id)
        runtime.perform(action: try XCTUnwrap(row.style.onTap), on: row)
        _ = runtime.flush()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        _ = runtime.flush()
    }

    private static func state(sendReadMessages: Bool = true, sendReadStories: Bool = true, saveDeletedMessages: Bool = true, deletedMark: String = "🧹", filters: [String] = [], hiddenMenuItems: [String] = []) -> Value {
        var fields: [String: Value] = ["ready": .bool(true), "ghost": .bool(false), "sendReadMessages": .bool(sendReadMessages), "sendReadStories": .bool(sendReadStories), "saveDeletedMessages": .bool(saveDeletedMessages), "deletedMark": .string(deletedMark)]
        for key in ["sendOnlinePackets", "sendTypingStatus", "markReadAfterAction", "saveEditsHistory", "disableAds", "messageFiltersEnabled", "floatingSidebar"] {
            fields[key] = .bool(true)
        }
        for key in ["sendOfflineAfterOnline", "useScheduledMessages", "alertBeforeOpeningStory", "streamerMode", "showMessageSeconds", "simpleQuotesAndReplies", "disableStories", "localPremium", "hideSimilarChannels", "hideAllChatsFolder", "hideFolderUnreadCounters", "hideBlockedUsers", "confirmStickers", "confirmVoice", "wideMessages", "serviceMessageTime"] {
            fields[key] = .bool(false)
        }
        fields["editedMark"] = .string("")
        fields["monospaceFont"] = .string("")
        fields["translationProvider"] = .string("telegram")
        fields["avatarCorners"] = .int(50)
        fields["messageFilters"] = .list(filters.map { .string($0) })
        fields["hiddenMenuItems"] = .list(hiddenMenuItems.map { .string($0) })
        return .record(fields)
    }

    private final class Harness {
        var calls: [String] = []
        var push: ((Value) -> Void)?
        var versionsArgs: [String] = []
        var deletedArgs: [String] = []
        var menuReply: Value?
        var confirmAccept = true
        let libraries = LoomTelegramLibraries.registry()

        init() {
            libraries.implementSource("igramSettings.state") { [unowned self] _, _, update in
                self.push = update
                return { self.push = nil }
            }
            libraries.implementSource("igramEditHistory.versions") { [unowned self] args, _, update in
                self.versionsArgs = args.map { $0.text }
                self.push = update
                return { self.push = nil }
            }
            libraries.implementSource("igramDeleted.list") { [unowned self] args, _, update in
                self.deletedArgs = args.map { $0.text }
                self.push = update
                return { self.push = nil }
            }
            for name in ["igramSettings.toggle", "igramSettings.reset", "igramSettings.setText", "igramSettings.setTranslationProvider", "igramSettings.setAvatarCorners", "igramSettings.addFilter", "igramSettings.removeFilter", "igramSettings.toggleMenuItem", "igramSettings.markAllRead", "igramSettings.openPeer", "igramDeleted.open", "ui.push", "ui.open", "ui.done"] {
                let short = name.hasPrefix("igramSettings.") ? String(name.dropFirst("igramSettings.".count)) : name
                libraries.implementAction(name) { [unowned self] args, _ in
                    self.calls.append(([short] + args.map { $0.text }).joined(separator: " "))
                }
            }
            libraries.implementAction("ui.menu") { [unowned self] args, call in
                self.calls.append("ui.menu " + args[0].text)
                if let reply = self.menuReply {
                    call.send(args[0].text, [reply])
                }
            }
            libraries.implementAction("ui.confirm") { [unowned self] args, call in
                self.calls.append("ui.confirm " + args[0].text)
                if self.confirmAccept {
                    call.send(args[0].text, [])
                }
            }
        }
    }

    private func runtime(_ h: Harness, _ name: String, package: String = "SettingsUI", state: [String: Value] = [:]) throws -> LoomRuntime {
        let doc = try Document(data: LoomCompiler.compile(try source(name, package: package), prelude: LoomPrelude.telegram, libraries: h.libraries, trust: .app).encoded())
        let runtime = LoomRuntime(document: doc, initialState: state, libraries: h.libraries, trust: .app)
        runtime.activateSources()
        _ = runtime.flush()
        return runtime
    }

    func testSettingsCompileOnlyForApps() throws {
        XCTAssertThrowsError(try LoomCompiler.compile(try source("settings.igram"), prelude: LoomPrelude.telegram, libraries: LoomTelegramLibraries.registry(), trust: .user))
    }

    func testRowsFollowTheSettings() throws {
        let h = Harness()
        let runtime = try runtime(h, "settings.igram")
        XCTAssertEqual(ids(runtime), [])
        h.push?(Self.state())
        XCTAssertEqual(ids(runtime), ["ghost", "sendReadMessages", "sendReadStories", "sendOnlinePackets", "sendTypingStatus", "sendOfflineAfterOnline", "useScheduledMessages", "alertBeforeOpeningStory", "saveDeletedMessages", "saveEditsHistory", "marks", "deletedMessages", "filters", "translationProvider", "confirmStickers", "confirmVoice", "menuItems", "showMessageSeconds", "streamerMode", "simpleQuotesAndReplies", "serviceMessageTime", "wideMessages", "floatingSidebar", "avatarCorners", "monospaceFont", "disableAds", "disableStories", "localPremium", "hideSimilarChannels", "hideAllChatsFolder", "hideFolderUnreadCounters", "openPeer", "markAllRead", "reset"])
        h.push?(Self.state(saveDeletedMessages: false))
        XCTAssertFalse(ids(runtime).contains("deletedMessages"))
        h.push?(Self.state(sendReadMessages: false))
        XCTAssertEqual(ids(runtime).firstIndex(of: "markReadAfterAction"), ids(runtime).firstIndex(of: "sendOfflineAfterOnline").map { $0 + 1 })
        h.push?(Self.state(sendReadStories: false))
        XCTAssertFalse(ids(runtime).contains("alertBeforeOpeningStory"))
        XCTAssertTrue(ids(runtime).contains("useScheduledMessages"))
    }

    func testTapsCallTheLibrary() throws {
        let h = Harness()
        let runtime = try runtime(h, "settings.igram")
        h.push?(Self.state())
        for id in ["ghost", "sendTypingStatus", "useScheduledMessages", "alertBeforeOpeningStory", "saveDeletedMessages", "streamerMode", "simpleQuotesAndReplies", "confirmStickers", "confirmVoice", "serviceMessageTime", "wideMessages", "floatingSidebar", "localPremium", "hideSimilarChannels", "hideAllChatsFolder", "hideFolderUnreadCounters", "reset"] {
            try tap(runtime, id)
        }
        XCTAssertEqual(h.calls, ["toggle ghost", "toggle sendTypingStatus", "toggle useScheduledMessages", "toggle alertBeforeOpeningStory", "toggle saveDeletedMessages", "toggle streamerMode", "toggle simpleQuotesAndReplies", "toggle confirmStickers", "toggle confirmVoice", "toggle serviceMessageTime", "toggle wideMessages", "toggle floatingSidebar", "toggle localPremium", "toggle hideSimilarChannels", "toggle hideAllChatsFolder", "toggle hideFolderUnreadCounters", "reset"])
    }

    func testLinksOpenPagesAndTools() throws {
        let h = Harness()
        let runtime = try runtime(h, "settings.igram")
        h.push?(Self.state())
        for id in ["marks", "deletedMessages", "filters", "menuItems", "monospaceFont", "openPeer"] {
            try tap(runtime, id)
        }
        XCTAssertEqual(h.calls, ["ui.push igram.marks {deletedMark: 🧹, editedMark: }", "ui.open igram.deleted {peerId: 0} modal", "ui.push igram.filters", "ui.push igram.menu", "ui.push igram.font {font: }", "ui.push igram.openpeer"])
        h.calls = []
        h.confirmAccept = false
        try tap(runtime, "markAllRead")
        XCTAssertEqual(h.calls, ["ui.confirm markAllReadConfirmed"])
        h.calls = []
        h.confirmAccept = true
        try tap(runtime, "markAllRead")
        XCTAssertEqual(h.calls, ["ui.confirm markAllReadConfirmed", "markAllRead"])
    }

    func testSelectorsPickFromMenus() throws {
        let h = Harness()
        let runtime = try runtime(h, "settings.igram")
        h.push?(Self.state())
        h.menuReply = .string("google")
        try tap(runtime, "translationProvider")
        h.menuReply = .int(25)
        try tap(runtime, "avatarCorners")
        XCTAssertEqual(h.calls, ["ui.menu pickProvider", "setTranslationProvider google", "ui.menu pickCorners", "setAvatarCorners 25"])
    }

    func testFiltersPageAddsAndRemovesFilters() throws {
        let h = Harness()
        let runtime = try runtime(h, "igram.filters", state: ["pattern": .string("  promo  ")])
        h.push?(Self.state(filters: ["spam", "ad.*"]))
        XCTAssertEqual(ids(runtime).filter { !$0.isEmpty && $0 != "pattern" }, ["messageFiltersEnabled", "hideBlockedUsers", "add", "filter.0", "filter.1"])
        try tap(runtime, "messageFiltersEnabled")
        try tap(runtime, "add")
        try tap(runtime, "add")
        h.confirmAccept = false
        try tap(runtime, "filter.0")
        h.confirmAccept = true
        try tap(runtime, "filter.1")
        XCTAssertEqual(h.calls, ["toggle messageFiltersEnabled", "addFilter promo", "ui.confirm removeConfirmed", "ui.confirm removeConfirmed", "removeFilter 1"])
    }

    func testMenuPageTogglesItems() throws {
        let h = Harness()
        let runtime = try runtime(h, "igram.menu")
        h.push?(Self.state(hiddenMenuItems: ["copy"]))
        XCTAssertEqual(ids(runtime), ["reply", "quote", "copy", "copyLink", "translate", "forward", "pin", "select", "edit", "save", "report", "delete"])
        try tap(runtime, "copy")
        try tap(runtime, "delete")
        XCTAssertEqual(h.calls, ["toggleMenuItem copy", "toggleMenuItem delete"])
    }

    func testTextPagesCompileAndOpenPeer() throws {
        let h = Harness()
        let marks = try runtime(h, "igram.marks", state: ["deletedMark": .string("🧹"), "editedMark": .string("")])
        XCTAssertEqual(ids(marks), ["deletedMark", "editedMark"])
        let font = try runtime(h, "igram.font", state: ["font": .string("Menlo")])
        XCTAssertEqual(ids(font), ["monospaceFont"])
        let peer = try runtime(h, "igram.openpeer", state: ["peerId": .string(" -1001234567890 ")])
        try tap(peer, "open")
        XCTAssertEqual(h.calls, ["openPeer -1001234567890"])
    }

    func testDeletedListShowsMessagesAndOpensThem() throws {
        let h = Harness()
        let runtime = try runtime(h, "igram.deleted", package: "ChatUI", state: ["peerId": .int(0)])
        XCTAssertEqual(h.deletedArgs, ["0"])
        h.push?(.record([
            "ready": .bool(true),
            "items": .list([
                .record(["peerId": .int(42), "namespace": .int(0), "id": .int(7), "chat": .string("Team"), "author": .string("Alice"), "text": .string("hello"), "date": .int(100)]),
                .record(["peerId": .int(43), "namespace": .int(0), "id": .int(8), "chat": .string("Bob"), "author": .string("Bob"), "text": .string(""), "date": .int(200)]),
            ]),
        ]))
        XCTAssertTrue(texts(runtime).contains("hello"))
        XCTAssertTrue(texts(runtime).contains { $0.hasPrefix("Team · Alice · ") })
        XCTAssertTrue(texts(runtime).contains { $0.hasPrefix("Bob · ") && !$0.contains("Bob · Bob") })
        try tap(runtime, "message.42.0.7")
        XCTAssertEqual(h.calls, ["igramDeleted.open 42 0 7", "ui.done"])
    }

    func testEditHistoryListsNewestVersionFirst() throws {
        let h = Harness()
        let runtime = try runtime(h, "igram.edithistory", state: ["peerId": .string("42"), "namespace": .int(0), "id": .int(7)])
        XCTAssertEqual(h.versionsArgs, ["42", "0", "7"])
        h.push?(.record([
            "ready": .bool(true),
            "current": .record(["text": .string("third"), "date": .int(300)]),
            "versions": .list([
                .record(["text": .string("first"), "date": .int(100), "replacedAt": .int(200)]),
                .record(["text": .string("second"), "date": .int(200), "replacedAt": .int(300)]),
            ]),
        ]))
        let shown = texts(runtime).filter { ["first", "second", "third"].contains($0) }
        XCTAssertEqual(shown, ["third", "second", "first"])
    }
}
