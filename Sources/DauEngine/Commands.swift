import Foundation

/// Names shared by the input method and the `dau` command.
public enum DauIDs {
    public static let bundle = "com.tranlynhathao.Dau"
    /// Distributed notification carrying a command as its object.
    public static let command = Notification.Name("com.tranlynhathao.dau.command")
}

/// What `dau` can ask the input method to do.
public enum Command: String, CaseIterable, Sendable {
    /// Vietnamese for the current application.
    case vi
    /// English for the current application.
    case en
    case toggle
    /// English for now, without changing what the application remembers (Neovim normal mode).
    case hold
    /// End `hold`.
    case release
    /// Read ~/.config/dau again.
    case reload
    /// Key log on / off (off deletes it).
    case logOn = "log-on"
    case logOff = "log-off"
    /// Swap in an update waiting as Dau.app.new, start it, and quit this copy.
    case restart
}
