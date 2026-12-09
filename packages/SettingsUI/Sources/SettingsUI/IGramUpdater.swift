import AlertsUI
import Cocoa
import Localization
import TelegramUtils
import TGUIKit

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
    static let launchDelay: TimeInterval = 5
    private static var checkedOnLaunch = false
    private static var isUpdating = false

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

    public static func install() {
        IGramRuntime.checkForUpdates = { window, manual in
            if manual {
                check(window: window, manual: true)
            } else {
                checkOnLaunch(window: window)
            }
        }
    }

    public static func checkOnLaunch(window: Window) {
        guard !checkedOnLaunch, isAvailable else {
            return
        }
        checkedOnLaunch = true
        DispatchQueue.main.asyncAfter(deadline: .now() + launchDelay) { [weak window] in
            if let window {
                check(window: window, manual: false)
            }
        }
    }

    public static func check(window: Window, manual: Bool) {
        guard isAvailable, let current = currentCommit else {
            if manual {
                alert(for: window, header: "IGram", info: L.iGram.updateUnavailable)
            }
            return
        }
        guard !isUpdating else {
            if manual {
                showModalText(for: window, text: L.iGram.updateDownloading)
            }
            return
        }
        latestBuild { build in
            guard let build else {
                if manual {
                    alert(for: window, header: "IGram", info: L.iGram.updateCheckFailed)
                }
                return
            }
            guard build.commit != current else {
                if manual {
                    alert(for: window, header: "IGram", info: L.iGram.updateUpToDate)
                }
                return
            }
            let summary = build.title.isEmpty ? String(build.commit.prefix(8)) : build.title + " (" + String(build.commit.prefix(8)) + ")"
            verifyAlert(for: window, header: "IGram", information: L.iGram.updateAvailable(summary), ok: L.iGram.updateInstall, cancel: L.iGram.updateLater, successHandler: { _ in
                prepare(build, window: window)
            })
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

    static func prepare(_ build: Build, window: Window) {
        guard let helperPath = helperPath, !isUpdating else {
            return
        }
        isUpdating = true
        showModalText(for: window, text: L.iGram.updateDownloading)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [helperPath, "prepare", "--repo", repository, "--run", String(build.runId), "--commit", build.commit, "--artifact", build.artifact]
        process.terminationHandler = { process in
            let succeeded = process.terminationStatus == 0
            DispatchQueue.main.async {
                if succeeded {
                    restart(window: window)
                } else {
                    failed(window: window)
                }
            }
        }
        do {
            try process.run()
        } catch {
            failed(window: window)
        }
    }

    static func restart(window: Window) {
        guard let helperPath = helperPath else {
            failed(window: window)
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [helperPath, "install", "--app", Bundle.main.bundlePath, "--pid", String(ProcessInfo.processInfo.processIdentifier), "--relaunch"]
        do {
            try process.run()
        } catch {
            failed(window: window)
            return
        }
        NSApp.terminate(nil)
    }

    static func failed(window: Window) {
        isUpdating = false
        alert(for: window, header: "IGram", info: L.iGram.updateFailed)
    }
}
