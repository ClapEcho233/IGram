import Cocoa
import Localization
import LoomCore
import LoomTelegram
import SwiftSignalKit

public enum IGramUpdater {
    struct Build {
        let runId: Int64
        let commit: String
        let title: String
        let artifact: String
    }

    struct Candidate {
        let runId: Int64
        let commit: String
        let title: String
    }

    static let defaultRepository = "ClapEcho233/IGram"
    static let maxResponseSize = 4 << 20
    private static var isUpdating = false
    private static var pendingBuild: Build?
    private static var lastQuietCheck: Date?
    static let quietCheckInterval: TimeInterval = 60 * 60
    private static let statePromise = ValuePromise<AppUpdateLoomLibrary.State>(AppUpdateLoomLibrary.State(status: .checking), ignoreRepeated: true)

    static var repository: String {
        return (Bundle.main.object(forInfoDictionaryKey: "IGramRepository") as? String) ?? defaultRepository
    }

    public static var currentCommit: String? {
        return Bundle.main.object(forInfoDictionaryKey: "IGramCommit") as? String
    }

    static var helperPath: String? {
        return Bundle.main.path(forResource: "update", ofType: "sh", inDirectory: "IGramUpdater")
    }

    public static var isAvailable: Bool {
        return currentCommit != nil && helperPath != nil
    }

    static var currentText: String {
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
        let commit = currentCommit.map { String($0.prefix(8)) } ?? ""
        return L.iGram.updateCurrent([version, commit].filter { !$0.isEmpty }.joined(separator: " · "))
    }

    static func summary(_ build: Build) -> String {
        let commit = String(build.commit.prefix(8))
        return build.title.isEmpty ? commit : build.title + " (" + commit + ")"
    }

    public static func libraries() -> LoomLibraries {
        check()
        return AppUpdateLoomLibrary.make(state: statePromise.get(), check: {
            IGramUpdater.check()
        }, download: {
            IGramUpdater.download()
        }, install: {})
    }

    public static var rowState: Signal<Value?, NoError> {
        return Signal { subscriber in
            Queue.mainQueue().async {
                if !isUpdating, isAvailable, lastQuietCheck.map({ Date().timeIntervalSince($0) >= quietCheckInterval }) ?? true {
                    lastQuietCheck = Date()
                    check()
                }
            }
            return (statePromise.get() |> map { state -> Value? in
                if case .available = state.status {
                    return .record(["status": .string("available")])
                }
                return .record(["status": .string("idle")])
            }).start(next: { value in
                subscriber.putNext(value)
            })
        }
    }

    static func check() {
        guard !isUpdating else {
            return
        }
        guard isAvailable, let current = currentCommit else {
            statePromise.set(AppUpdateLoomLibrary.State(status: .failed(L.iGram.updateUnavailable)))
            return
        }
        statePromise.set(AppUpdateLoomLibrary.State(status: .checking))
        latestBuild { build in
            guard !isUpdating else {
                return
            }
            guard let build else {
                pendingBuild = nil
                statePromise.set(AppUpdateLoomLibrary.State(status: .failed(L.iGram.updateCheckFailed)))
                return
            }
            if build.commit == current {
                pendingBuild = nil
                statePromise.set(AppUpdateLoomLibrary.State(status: .upToDate, text: L.iGram.updateUpToDate + "\n" + currentText))
            } else {
                pendingBuild = build
                statePromise.set(AppUpdateLoomLibrary.State(status: .available, version: summary(build), text: currentText))
            }
        }
    }

    static func download() {
        guard let build = pendingBuild, let helperPath = helperPath, !isUpdating else {
            return
        }
        isUpdating = true
        statePromise.set(AppUpdateLoomLibrary.State(status: .downloading(current: 0, total: 0), version: summary(build), text: L.iGram.updateDownloading))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [helperPath, "prepare", "--repo", repository, "--run", String(build.runId), "--commit", build.commit, "--artifact", build.artifact]
        process.terminationHandler = { process in
            let succeeded = process.terminationStatus == 0
            DispatchQueue.main.async {
                if succeeded {
                    restart()
                } else {
                    failed()
                }
            }
        }
        do {
            try process.run()
        } catch {
            failed()
        }
    }

    static func request(_ path: String, completion: @escaping (Any?) -> Void) {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/\(path)") else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("IGram", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            var object: Any?
            if let data, data.count <= maxResponseSize, (response as? HTTPURLResponse)?.statusCode == 200 {
                object = try? JSONSerialization.jsonObject(with: data)
            }
            DispatchQueue.main.async {
                completion(object)
            }
        }.resume()
    }

    static func candidates(_ object: Any?) -> [Candidate] {
        let runs = ((object as? [String: Any])?["workflow_runs"] as? [[String: Any]]) ?? []
        return runs.compactMap { run in
            guard let runId = (run["id"] as? NSNumber)?.int64Value, let commit = run["head_sha"] as? String else {
                return nil
            }
            if let owner = (run["head_repository"] as? [String: Any])?["full_name"] as? String, owner != repository {
                return nil
            }
            let title = ((run["display_title"] as? String) ?? "").components(separatedBy: "\n").first ?? ""
            return Candidate(runId: runId, commit: commit, title: title)
        }
    }

    static func releaseArtifact(_ object: Any?) -> String? {
        let artifacts = ((object as? [String: Any])?["artifacts"] as? [[String: Any]]) ?? []
        for artifact in artifacts {
            guard let name = artifact["name"] as? String, (artifact["expired"] as? Bool) != true else {
                continue
            }
            if name.hasPrefix("IGram-") && name.hasSuffix("-Release") {
                return name
            }
        }
        return nil
    }

    static func latestBuild(completion: @escaping (Build?) -> Void) {
        request("actions/workflows/build.yml/runs?branch=master&status=success&per_page=10") { object in
            firstWithArtifact(candidates(object)[...], completion: completion)
        }
    }

    static func firstWithArtifact(_ candidates: ArraySlice<Candidate>, completion: @escaping (Build?) -> Void) {
        guard let candidate = candidates.first else {
            completion(nil)
            return
        }
        request("actions/runs/\(candidate.runId)/artifacts") { object in
            if let artifact = releaseArtifact(object) {
                completion(Build(runId: candidate.runId, commit: candidate.commit, title: candidate.title, artifact: artifact))
            } else {
                firstWithArtifact(candidates.dropFirst(), completion: completion)
            }
        }
    }

    static func restart() {
        guard let helperPath = helperPath else {
            failed()
            return
        }
        statePromise.set(AppUpdateLoomLibrary.State(status: .installing))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [helperPath, "install", "--app", Bundle.main.bundlePath, "--pid", String(ProcessInfo.processInfo.processIdentifier), "--relaunch"]
        do {
            try process.run()
        } catch {
            failed()
            return
        }
        NSApp.terminate(nil)
    }

    static func failed() {
        isUpdating = false
        statePromise.set(AppUpdateLoomLibrary.State(status: .failed(L.iGram.updateFailed), text: currentText))
    }
}
