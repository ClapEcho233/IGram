import XCTest
@testable import LoomCompiler
@testable import LoomCore
import LoomTelegram

final class IGramSettingsFlowTests: XCTestCase {
    private func source(_ name: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent("SettingsUI/Sources/SettingsUI/Loom/\(name).loom"), encoding: .utf8)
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
    }

    private static func state(sendReadMessages: Bool = true, sendReadStories: Bool = true, deletedMark: String = "🧹") -> Value {
        var fields: [String: Value] = ["ready": .bool(true), "ghost": .bool(false), "sendReadMessages": .bool(sendReadMessages), "sendReadStories": .bool(sendReadStories), "deletedMark": .string(deletedMark)]
        for key in ["sendOnlinePackets", "sendTypingStatus", "markReadAfterAction", "saveDeletedMessages", "saveEditsHistory", "disableAds"] {
            fields[key] = .bool(true)
        }
        for key in ["sendOfflineAfterOnline", "useScheduledMessages", "alertBeforeOpeningStory", "streamerMode", "showMessageSeconds", "simpleQuotesAndReplies", "disableStories", "localPremium", "hideSimilarChannels", "hideAllChatsFolder", "hideFolderUnreadCounters"] {
            fields[key] = .bool(false)
        }
        return .record(fields)
    }

    private final class Harness {
        var calls: [String] = []
        var push: ((Value) -> Void)?
        var versionsArgs: [String] = []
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
            for name in ["toggle", "reset"] {
                libraries.implementAction("igramSettings." + name) { [unowned self] args, _ in
                    self.calls.append(([name] + args.map { $0.text }).joined(separator: " "))
                }
            }
        }
    }

    private func runtime(_ h: Harness, _ name: String, state: [String: Value] = [:]) throws -> LoomRuntime {
        let doc = try Document(data: LoomCompiler.compile(try source(name), prelude: LoomPrelude.telegram, libraries: h.libraries, trust: .app).encoded())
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
        XCTAssertEqual(ids(runtime), ["ghost", "sendReadMessages", "sendReadStories", "sendOnlinePackets", "sendTypingStatus", "sendOfflineAfterOnline", "useScheduledMessages", "alertBeforeOpeningStory", "saveDeletedMessages", "saveEditsHistory", "showMessageSeconds", "streamerMode", "simpleQuotesAndReplies", "disableAds", "disableStories", "localPremium", "hideSimilarChannels", "hideAllChatsFolder", "hideFolderUnreadCounters", "reset"])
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
        for id in ["ghost", "sendTypingStatus", "useScheduledMessages", "alertBeforeOpeningStory", "saveDeletedMessages", "streamerMode", "simpleQuotesAndReplies", "localPremium", "hideSimilarChannels", "hideAllChatsFolder", "hideFolderUnreadCounters", "reset"] {
            try tap(runtime, id)
        }
        XCTAssertEqual(h.calls, ["toggle ghost", "toggle sendTypingStatus", "toggle useScheduledMessages", "toggle alertBeforeOpeningStory", "toggle saveDeletedMessages", "toggle streamerMode", "toggle simpleQuotesAndReplies", "toggle localPremium", "toggle hideSimilarChannels", "toggle hideAllChatsFolder", "toggle hideFolderUnreadCounters", "reset"])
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
