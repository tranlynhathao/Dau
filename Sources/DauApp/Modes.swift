import AppKit
import DauEngine
import ServiceManagement

/// Vietnamese or English, remembered per application; the menu bar letter; settings.
/// Used on the main thread only.
final class Modes: NSObject, NSMenuDelegate, @unchecked Sendable {
    static let shared = Modes()

    private let defaults = UserDefaults.standard
    private var perApp: [String: Bool]
    private(set) var app = ""
    /// English for now (Neovim normal mode), whatever the application remembers.
    private(set) var held = false
    private(set) var orthography: Orthography
    private(set) var english = EnglishWords.load()
    private var item: NSStatusItem?
    private var shownTitle = ""
    private var savedMode = ""
    /// Accessibility access is still missing.
    var waiting = false { didSet { show() } }

    override init() {
        perApp = defaults.dictionary(forKey: "perApp") as? [String: Bool] ?? [:]
        orthography = defaults.string(forKey: "orthography") == "modern" ? .modern : .old
        super.init()
        DistributedNotificationCenter.default().addObserver(
            forName: DauIDs.command, object: nil, queue: .main
        ) { note in
            Modes.shared.run(Command(rawValue: note.object as? String ?? ""))
        }
    }

    private lazy var fallback = defaults.object(forKey: "default") as? Bool ?? true

    var vietnamese: Bool { !held && (perApp[app] ?? fallback) }

    func activate(app bundle: String) {
        app = bundle
        held = false
        show(reset: true)
    }

    /// Accessibility was taken away while running: show "!" and wait for it again.
    func lostAccess() {
        guard !waiting else { return }
        waiting = true
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { timer in
            guard AXIsProcessTrusted() else { return }
            timer.invalidate()
            Typist.shared.resume()
            Modes.shared.waiting = false
        }
    }

    func set(vietnamese: Bool) {
        held = false
        perApp[app] = vietnamese
        defaults.set(perApp, forKey: "perApp")
        defaults.set(vietnamese, forKey: "default")
        fallback = vietnamese
        show(reset: true)
    }

    func toggle() { set(vietnamese: !vietnamese) }

    /// ⌥. was pressed while `bundle` was in front, and the typing thread has already switched.
    /// The choice belongs to that application, even if another one is in front by now.
    func set(vietnamese: Bool, for bundle: String) {
        guard bundle != app else { return set(vietnamese: vietnamese) }
        perApp[bundle] = vietnamese
        defaults.set(perApp, forKey: "perApp")
    }

    func run(_ command: Command?) {
        switch command {
        case .vi: set(vietnamese: true)
        case .en: set(vietnamese: false)
        case .toggle: toggle()
        case .hold:
            held = true
            show(reset: true)
        case .release:
            held = false
            show()
        case .reload:
            english = EnglishWords.load()
            publish(reset: false)
        case .quit:
            NSApp.terminate(nil)
        case nil: break
        }
    }

    // MARK: Menu bar

    /// Called on every app switch, so it only touches what changed. The menu is built when it
    /// opens and emptied when it closes: nothing of it stays in memory in between.
    func show(reset: Bool = false) {
        publish(reset: reset)
        let mode = vietnamese ? "vi" : "en"
        if mode != savedMode {
            savedMode = mode
            defaults.set(mode, forKey: "mode")
        }
        if item == nil {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            let menu = NSMenu()
            menu.delegate = self
            item?.menu = menu
        }
        let letter = waiting ? "!" : vietnamese ? "V" : held ? "e" : "E"
        let title = Log.shared.on ? letter + "•" : letter
        guard title != shownTitle else { return }
        shownTitle = title
        item?.button?.attributedTitle = NSAttributedString(
            string: title,
            attributes: [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold)])
        item?.button?.toolTip =
            waiting
            ? "Dấu cần quyền Accessibility"
            : vietnamese ? "Dấu: tiếng Việt (⌥. để đổi)" : "Dấu: tiếng Anh (⌥. để đổi)"
    }

    /// Hands the typing thread what it needs, in one piece.
    private func publish(reset: Bool) {
        Typist.shared.update(
            Typist.Settings(
                vietnamese: vietnamese, orthography: orthography, english: english,
                app: app, spacer: !Self.noSuggestionBox.contains(app),
                logging: Log.shared.on && !Log.private.contains(app)),
            reset: reset)
    }

    /// Apps with no inline suggestion that could take a backspace (terminals, code editors,
    /// Spotlight): fixes there skip the empty character and its extra backspace.
    static let noSuggestionBox: Set<String> = [
        "com.mitchellh.ghostty", "com.apple.Terminal", "com.googlecode.iterm2",
        "com.github.wez.wezterm", "org.alacritty", "net.kovidgoyal.kitty", "dev.warp.Warp-Stable",
        "co.zeit.hyper", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed",
        "com.apple.dt.Xcode", "com.sublimetext.4", "com.apple.Spotlight",
    ]

    func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }
    func menuDidClose(_ menu: NSMenu) {
        DispatchQueue.main.async { menu.removeAllItems() }
    }

    private func fill(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
            i.target = self
            i.state = on ? .on : .off
            menu.addItem(i)
        }
        if waiting {
            add("Cấp quyền Accessibility…", #selector(openAccessibility))
            menu.addItem(.separator())
        }
        add("Tiếng Việt", #selector(chooseVietnamese), on: vietnamese)
        add("Tiếng Anh", #selector(chooseEnglish), on: !vietnamese)
        menu.addItem(.separator())
        add("Dấu kiểu cũ (hòa, thủy)", #selector(chooseOld), on: orthography == .old)
        add("Dấu kiểu mới (hoà, thuỷ)", #selector(chooseModern), on: orthography == .modern)
        menu.addItem(.separator())
        add("Từ tiếng Anh giữ nguyên…", #selector(openEnglishList))
        add("Ghi nhật ký phím để báo lỗi (5 phút)", #selector(toggleLog), on: Log.shared.on)
        if Log.shared.on { add("Mở nhật ký phím", #selector(revealLog)) }
        add("Mở cùng máy", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        add("Giới thiệu Dấu", #selector(about))
        add("Thoát Dấu", #selector(quit))
    }

    @objc func chooseVietnamese() { set(vietnamese: true) }
    @objc func chooseEnglish() { set(vietnamese: false) }
    @objc func chooseOld() { setOrthography(.old) }
    @objc func chooseModern() { setOrthography(.modern) }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func toggleLog() {
        Log.shared.set(!Log.shared.on)
        show()
    }

    @objc func revealLog() {
        NSWorkspace.shared.activateFileViewerSelecting([Log.url])
    }

    @objc func about() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(
                string: "Bộ gõ tiếng Việt Telex cho macOS.\nhttps://github.com/tranlynhathao/Dau",
                attributes: [.font: NSFont.systemFont(ofSize: 11)])
        ])
    }

    private func setOrthography(_ o: Orthography) {
        orthography = o
        defaults.set(o == .modern ? "modern" : "old", forKey: "orthography")
        show()
    }

    @objc func toggleLogin() {
        let service = SMAppService.mainApp
        if service.status == .enabled {
            try? service.unregister()
        } else {
            try? service.register()
        }
        show()
    }

    @objc func openAccessibility() {
        let url = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let u = URL(string: url) { NSWorkspace.shared.open(u) }
    }

    @objc func openEnglishList() {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/dau")
        let file = dir.appendingPathComponent("english.txt")
        if !FileManager.default.fileExists(atPath: file.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? "# Từ tiếng Anh được ghi nguyên như gõ, mỗi dòng một từ.\n".write(
                to: file, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.open(file)
    }
}
