import AppKit
import DauEngine
import ServiceManagement

/// Vietnamese or English, remembered per application; the menu bar letter; settings.
/// Used on the main thread only.
final class Modes: NSObject, @unchecked Sendable {
    static let shared = Modes()

    private let defaults = UserDefaults.standard
    private var perApp: [String: Bool]
    private(set) var app = ""
    /// English for now (Neovim normal mode), whatever the application remembers.
    private(set) var held = false
    private(set) var orthography: Orthography
    private(set) var english = EnglishWords.load()
    private var item: NSStatusItem?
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
        show()
    }

    func set(vietnamese: Bool) {
        Typist.shared.reset()
        held = false
        perApp[app] = vietnamese
        defaults.set(perApp, forKey: "perApp")
        defaults.set(vietnamese, forKey: "default")
        fallback = vietnamese
        show()
    }

    func toggle() { set(vietnamese: !vietnamese) }

    func run(_ command: Command?) {
        switch command {
        case .vi: set(vietnamese: true)
        case .en: set(vietnamese: false)
        case .toggle: toggle()
        case .hold:
            Typist.shared.reset()
            held = true
            show()
        case .release:
            held = false
            show()
        case .reload:
            english = EnglishWords.load()
        case .restart:
            #if !DAU_RELEASE
                restartWithStagedBuild()
            #endif
        case nil: break
        }
    }

    // MARK: Menu bar

    func show() {
        defaults.set(vietnamese ? "vi" : "en", forKey: "mode")
        if item == nil {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        }
        let letter = waiting ? "!" : vietnamese ? "V" : held ? "e" : "E"
        let title = Log.shared.on ? letter + "•" : letter
        item?.button?.attributedTitle = NSAttributedString(
            string: title,
            attributes: [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold)])
        item?.button?.toolTip =
            waiting
            ? "Dấu cần quyền Accessibility"
            : vietnamese ? "Dấu: tiếng Việt (⌥. để đổi)" : "Dấu: tiếng Anh (⌥. để đổi)"
        item?.menu = makeMenu()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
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
        add("Ghi nhật ký phím để báo lỗi (30 phút)", #selector(toggleLog), on: Log.shared.on)
        if Log.shared.on { add("Mở nhật ký phím", #selector(revealLog)) }
        add("Mở cùng máy", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        add("Giới thiệu Dấu", #selector(about))
        add("Thoát Dấu", #selector(quit))
        return menu
    }

    @objc func chooseVietnamese() { set(vietnamese: true) }
    @objc func chooseEnglish() { set(vietnamese: false) }
    @objc func chooseOld() { setOrthography(.old) }
    @objc func chooseModern() { setOrthography(.modern) }
    @objc func quit() { NSApp.terminate(nil) }

    #if !DAU_RELEASE
        /// Source builds (scripts/install.sh): swap in Dau.app.new if it is a validly signed Dấu,
        /// then start it through Launch Services so it keeps its own Accessibility grant.
        private func restartWithStagedBuild() {
            let fm = FileManager.default
            let current = Bundle.main.bundleURL
            let staged = current.deletingLastPathComponent().appendingPathComponent("Dau.app.new")
            guard fm.fileExists(atPath: staged.path) else { return }
            guard Bundle(url: staged)?.bundleIdentifier == Bundle.main.bundleIdentifier,
                Self.validlySigned(staged)
            else {
                try? fm.removeItem(at: staged)
                return
            }
            guard (try? fm.replaceItemAt(current, withItemAt: staged)) != nil else { return }
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: current, configuration: config) { _, _ in
                DispatchQueue.main.async { NSApp.terminate(nil) }
            }
        }

        private static func validlySigned(_ url: URL) -> Bool {
            var code: SecStaticCode?
            guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else { return false }
            var requirement: SecRequirement?
            let text = "identifier \"com.tranlynhathao.Dau\"" as CFString
            guard SecRequirementCreateWithString(text, [], &requirement) == errSecSuccess else { return false }
            let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
            return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
        }
    #endif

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
