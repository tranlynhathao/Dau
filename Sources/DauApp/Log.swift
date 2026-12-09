import AppKit
import DauEngine
import os

/// Optional key log for bug reports. It records what is typed, so: it is switched on only from
/// the menu and shows a dot in the menu bar while on; it records only keys Dấu works on
/// (Vietnamese mode, a plain keyboard layout), never keys in password managers, and none at
/// all in password fields (macOS hands no keys to Dấu there); the file never passes 256 KB, and
/// at most 64 lines wait to be written; it turns itself off and deletes the file after
/// 5 minutes and when Dấu quits; and it is readable only by its owner
/// (~/Library/Logs/Dau/keys.log, 0600 in 0700).
final class Log: @unchecked Sendable {
    static let shared = Log()
    static let limit: TimeInterval = 5 * 60
    static let maxBytes = 256 * 1024
    /// Lines waiting for the disk; more than this are dropped, so typed text cannot pile up
    /// in memory behind a slow write.
    static let maxPending = 64
    /// Apps never logged.
    static let `private`: Set<String> = [
        "com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop",
        "com.apple.keychainaccess", "com.apple.Passwords", "org.keepassxc.keepassxc",
        "com.dashlane.dashlanephonefinal", "com.lastpass.LastPass",
    ]
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/Dau/keys.log")

    /// Main thread.
    private(set) var on = false
    private var timer: Timer?
    /// The file is written on a queue of its own, never on the typing thread.
    private let queue = DispatchQueue(label: "Dấu log", qos: .utility)
    private var handle: FileHandle?  // queue only
    private var written = 0  // queue only
    private let pending = OSAllocatedUnfairLock(initialState: 0)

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
            written = 0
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
        let room = pending.withLock { waiting -> Bool in
            guard waiting < Self.maxPending else { return false }
            waiting += 1
            return true
        }
        guard room else { return }
        let time = Date().timeIntervalSince1970
        queue.async {
            defer { self.pending.withLock { $0 -= 1 } }
            guard let handle = self.handle, self.written < Self.maxBytes else { return }
            let line = "\(String(format: "%.3f", time))\t\(app)\t\(key)\t\(edit)\t\(shown)\n"
            let data = Data(line.utf8)
            // The limit is on the file: a line that would pass it is not written, nor any after.
            guard self.written + data.count <= Self.maxBytes else {
                self.written = Self.maxBytes
                return
            }
            self.written += data.count
            try? handle.write(contentsOf: data)
        }
    }
}
