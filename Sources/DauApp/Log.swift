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

    /// Main thread.
    private(set) var on = false
    private var timer: Timer?
    /// The file is written on a queue of its own, never on the typing thread.
    private let queue = DispatchQueue(label: "Dấu log", qos: .utility)
    private var handle: FileHandle?  // queue only

    init() {
        // A log left from an earlier run is never resumed silently.
        try? FileManager.default.removeItem(at: Self.url)
    }

    func set(_ on: Bool) {
        timer?.invalidate()
        timer = nil
        let opened = queue.sync { () -> Bool in
            try? handle?.close()
            handle = nil
            try? FileManager.default.removeItem(at: Self.url)
            return on && open()
        }
        self.on = opened
        guard opened else { return }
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

    func write(key: Key, edit: Edit, shown: String, app: String) {
        let time = Date().timeIntervalSince1970
        queue.async {
            guard let handle = self.handle else { return }
            let line = "\(String(format: "%.3f", time))\t\(app)\t\(key)\t\(edit)\t\(shown)\n"
            try? handle.write(contentsOf: Data(line.utf8))
        }
    }
}
