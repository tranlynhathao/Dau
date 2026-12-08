import AppKit
import DauEngine

/// Optional key log for bug reports. It records what is typed, so it is switched on only from
/// the menu, shows a dot in the menu bar while on, turns itself off and deletes the file after
/// 30 minutes, and is readable only by its owner (~/Library/Logs/Dau/keys.log, 0600 in 0700).
final class Log: @unchecked Sendable {
    static let shared = Log()
    static let limit: TimeInterval = 30 * 60
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/Dau/keys.log")

    private(set) var on = false
    private var handle: FileHandle?
    private var timer: Timer?

    init() {
        // A log left from an earlier run is never resumed silently.
        try? FileManager.default.removeItem(at: Self.url)
    }

    func set(_ on: Bool) {
        timer?.invalidate()
        timer = nil
        try? handle?.close()
        handle = nil
        self.on = false
        try? FileManager.default.removeItem(at: Self.url)
        guard on, open() else { return }
        self.on = true
        timer = Timer.scheduledTimer(withTimeInterval: Self.limit, repeats: false) { _ in
            Log.shared.set(false)
            Modes.shared.show()
        }
    }

    private func open() -> Bool {
        let fm = FileManager.default
        let dir = Self.url.deletingLastPathComponent()
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
            guard fm.createFile(atPath: Self.url.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { return false }
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.url.path)
            handle = try FileHandle(forWritingTo: Self.url)
            return true
        } catch {
            return false
        }
    }

    func write(key: Key, edit: Edit, shown: String) {
        guard on, let handle else { return }
        let time = String(format: "%.3f", Date().timeIntervalSince1970)
        let line = "\(time)\t\(Modes.shared.app)\t\(key)\t\(edit)\t\(shown)\n"
        try? handle.write(contentsOf: Data(line.utf8))
    }
}
