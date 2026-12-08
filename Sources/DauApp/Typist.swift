import AppKit
import Carbon
import DauEngine

/// Watches the keyboard and types straight into the focused application: letters go through
/// untouched, and a key that changes the word deletes only what differs and types the new part.
final class Typist: @unchecked Sendable {
    static let shared = Typist()

    /// Marks the events we post, so they are not handled a second time.
    static let marker: Int64 = 0x4441_5531
    private static let backspaceKey: CGKeyCode = 51

    private var typer = DirectTyper()
    private var tap: CFMachPort?
    private let source = CGEventSource(stateID: .privateState)
    /// The selected input source is a plain keyboard layout (ABC, US…). With Pinyin, Apple's
    /// Vietnamese or any other input method selected, Dấu stays out of the way.
    private var layoutSelected = true

    private static let ending: Set<Int64> = [
        36, 76, 48, 53, 123, 124, 125, 126, 115, 119, 116, 121, 117,
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111,
    ]

    var running: Bool { tap != nil }

    /// Starts watching; false until Accessibility access is granted.
    func start() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [
            .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged, .rightMouseDragged,
        ]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                eventsOfInterest: mask,
                callback: { proxy, type, event, _ in Typist.shared.handle(proxy, type, event) },
                userInfo: nil)
        else { return false }
        self.tap = tap
        let loop = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), loop, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        updateLayout()
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: .main
        ) { _ in Typist.shared.updateLayout() }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Typist.shared.reset()
            Modes.shared.activate(app: app?.bundleIdentifier ?? "")
        }
        return true
    }

    func reset() { typer.reset() }

    private func updateLayout() {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
            let raw = TISGetInputSourceProperty(current, kTISPropertyInputSourceType)
        else { return }
        let type = Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
        layoutSelected = type == (kTISTypeKeyboardLayout as String)
        typer.reset()
    }

    private func handle(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent)
        -> Unmanaged<CGEvent>?
    {
        let pass = Unmanaged.passUnretained(event)
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            typer.reset()
            return pass
        case .keyDown:
            break
        default:
            typer.reset()  // a click moves the cursor
            return pass
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.marker { return pass }

        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        if code == 47, flags == .maskAlternate {  // ⌥.
            typer.reset()
            Modes.shared.toggle()
            return nil
        }
        let modes = Modes.shared
        typer.vietnamese = layoutSelected && modes.vietnamese
        typer.composer.telex.orthography = modes.orthography
        typer.composer.english = modes.english

        let key: Key
        if !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty {
            key = .shortcut
        } else if code == 51 {
            key = .backspace
        } else if Self.ending.contains(code) {
            key = .other
        } else {
            var length = 0
            var chars = [UniChar](repeating: 0, count: 4)
            event.keyboardGetUnicodeString(
                maxStringLength: chars.count, actualStringLength: &length, unicodeString: &chars)
            key = .text(String(utf16CodeUnits: chars, count: length))
        }

        let edit = typer.handle(key)
        Log.shared.write(key: key, edit: edit, shown: typer.shown)
        switch edit {
        case .pass:
            return pass
        case .replace(var delete, var insert, let thenPass):
            // The same order OpenKey uses (with its "fix recommend browser" option on, as the
            // user has it): an empty character first, so a suggestion box cannot take the
            // first backspace; then the backspaces; then the new text in one event.
            if delete > 0, modes.app != "com.apple.Spotlight" {
                postText("\u{202F}", proxy)
                delete += 1
            }
            for _ in 0..<delete { postKey(Self.backspaceKey, flags: nil, proxy) }
            var control = false
            if thenPass {
                if case .text(let s) = key, !s.isEmpty, s.unicodeScalars.allSatisfy({ $0.value >= 0x20 }) {
                    insert += s
                } else {
                    control = true
                }
            }
            postText(insert, proxy)
            if control {
                // Return, Tab, an arrow: sent after the fix, as a key of its own.
                postKey(CGKeyCode(code), flags: event.flags, proxy)
            }
            return nil
        }
    }

    /// Types `text` as Unicode, at most 16 UTF-16 units per event (as OpenKey does).
    private func postText(_ text: String, _ proxy: CGEventTapProxy) {
        var units = Array(text.utf16)
        while !units.isEmpty {
            let chunk = Array(units.prefix(16))
            units.removeFirst(chunk.count)
            for down in [true, false] {
                guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
                else { continue }
                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
                e.setIntegerValueField(.eventSourceUserData, value: Self.marker)
                e.tapPostEvent(proxy)
            }
        }
    }

    /// A key press and release; flags left as the event source makes them unless given.
    private func postKey(_ key: CGKeyCode, flags: CGEventFlags?, _ proxy: CGEventTapProxy) {
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            if let flags { e.flags = flags }
            e.setIntegerValueField(.eventSourceUserData, value: Self.marker)
            e.tapPostEvent(proxy)
        }
    }
}
