import Foundation
import DauEngine

/// Optional key log for chasing typing bugs: off unless `dau log on`. It records what was
/// typed, so it stays on this Mac (~/Library/Logs/Dau/keys.log) and `dau log off` deletes it.
final class Log: @unchecked Sendable {
    static let shared = Log()

    private(set) var on = UserDefaults.standard.bool(forKey: "log")
    private var handle: FileHandle?
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/Dau/keys.log")

    func set(_ on: Bool) {
        self.on = on
        UserDefaults.standard.set(on, forKey: "log")
        try? handle?.close()
        handle = nil
        if !on { try? FileManager.default.removeItem(at: Self.url) }
    }

    func write(key: Key, edit: Edit, shown: String) {
        guard on else { return }
        if handle == nil {
            let dir = Self.url.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: Self.url.path) {
                FileManager.default.createFile(atPath: Self.url.path, contents: nil, attributes: [.posixPermissions: 0o600])
            }
            handle = try? FileHandle(forWritingTo: Self.url)
            _ = try? handle?.seekToEnd()
        }
        let time = String(format: "%.3f", Date().timeIntervalSince1970)
        let line = "\(time)\t\(Modes.shared.app)\t\(key)\t\(edit)\t\(shown)\n"
        try? handle?.write(contentsOf: Data(line.utf8))
    }
}
