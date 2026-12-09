import AppKit
import Carbon
import DauEngine
import os

/// Watches the keyboard and types straight into the focused application: letters go through
/// untouched, and a key that changes the word deletes only what differs and types the new part.
///
/// Keys are handled on a thread of their own at the highest priority, so a busy main thread
/// (the menu open, an app switch) never holds a key back. The main thread talks to it only
/// through `update` and `reset`, which leave a note under a lock for the next key to pick up.
final class Typist: @unchecked Sendable {
    static let shared = Typist()

    /// Marks the events we post, so they are not handled a second time.
    static let marker: Int64 = 0x4441_5531
    static let backspaceKey: CGKeyCode = 51
    /// UTF-16 units read from one key event. A key types one or two; text put in by another
    /// tool (an expander, an emoji picker) can be longer than any buffer.
    private static let textUnits = 32

    /// What to do with an event. Deciding sends nothing (the events to send are only made), so
    /// the whole decision can be timed and checked without a tap: `Dau --bench`.
    enum Plan {
        /// Let the event through as it is.
        case pass
        /// Swallow it.
        case drop
        /// Swallow it and send these in its place.
        case post([CGEvent])
    }

    /// What the typing thread needs from the rest of the app.
    struct Settings {
        var vietnamese = true
        var orthography = Orthography.old
        var english = EnglishWords()
        var app = ""
        /// Type an empty character before backspaces (apps with a suggestion box).
        var spacer = true
        var logging = false
    }

    /// Notes from the main thread, read by the typing thread before each event.
    private struct Inbox {
        var settings: Settings?
        var reset = false
        /// The selected input source is a plain keyboard layout (ABC, US…). With Pinyin,
        /// Apple's Vietnamese or any other input method selected, Dấu stays out of the way.
        var layoutSelected = true
    }
    private let inbox = OSAllocatedUnfairLock(initialState: Inbox())

    // Typing thread only.
    private var typer = DirectTyper()
    private var settings = Settings()
    private var layoutSelected = true
    private let source = CGEventSource(stateID: .privateState)

    private var tap: CFMachPort?

    private static let ending: Set<Int64> = [
        36, 76, 48, 53, 123, 124, 125, 126, 115, 119, 116, 121, 117,
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111,
    ]

    var running: Bool { tap != nil }

    /// Starts watching; false until Accessibility access is granted.
    func start() -> Bool {
        if tap != nil { return true }
        // A click moves the cursor, and so may the end of a drag. The drag itself is not
        // watched: its events come by the hundred, each would wait for this process, and the
        // word was already forgotten when the button went down.
        let types: [CGEventType] = [
            .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseUp, .rightMouseUp,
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
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), loop, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "Dấu keys"
        thread.qualityOfService = .userInteractive
        thread.stackSize = 1 << 19
        thread.start()

        updateLayout()
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: .main
        ) { _ in Typist.shared.updateLayout() }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Modes.shared.activate(app: app?.bundleIdentifier ?? "")  // settings and reset at once
        }
        // After sleep or a session switch, what is on screen is no longer what we remember.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in Typist.shared.reset() }
        }
        return true
    }

    /// Turn the tap back on (Accessibility granted again).
    func resume() {
        reset()
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    /// Forget the word being typed (from the main thread).
    func reset() { inbox.withLock { $0.reset = true } }

    /// New settings from the main thread; with `reset`, the word is forgotten in the same step,
    /// so no key is handled with the new app's settings and the old app's word, or the reverse.
    func update(_ settings: Settings, reset: Bool) {
        inbox.withLock {
            $0.settings = settings
            if reset { $0.reset = true }
        }
    }

    private func updateLayout() {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
            let raw = TISGetInputSourceProperty(current, kTISPropertyInputSourceType)
        else { return }
        let type = Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
        let selected = type == (kTISTypeKeyboardLayout as String)
        inbox.withLock {
            $0.layoutSelected = selected
            $0.reset = true
        }
    }

    /// Takes in what the main thread left; costs one uncontended lock per event.
    private func readInbox() {
        let note = inbox.withLock { box -> Inbox in
            let note = box
            box.settings = nil
            box.reset = false
            return note
        }
        if note.reset { typer.reset() }
        layoutSelected = note.layoutSelected
        if let s = note.settings {
            if s.orthography != settings.orthography { typer.composer.telex.orthography = s.orthography }
            typer.composer.english = s.english
            settings = s
        }
        typer.vietnamese = layoutSelected && settings.vietnamese
    }

    private func handle(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent)
        -> Unmanaged<CGEvent>?
    {
        switch plan(type, event) {
        case .pass:
            return Unmanaged.passUnretained(event)
        case .drop:
            return nil
        case .post(let events):
            for e in events { e.tapPostEvent(proxy) }
            return nil
        }
    }

    /// Typing thread only.
    func plan(_ type: CGEventType, _ event: CGEvent) -> Plan {
        readInbox()
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            typer.reset()
            if AXIsProcessTrusted() {
                if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            } else {
                // Accessibility was taken away: stop, and say so in the menu bar.
                DispatchQueue.main.async { Modes.shared.lostAccess() }
            }
            return .pass
        case .keyDown:
            break
        default:
            typer.reset()  // a click or the end of a drag: the cursor may have moved
            return .pass
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.marker { return .pass }

        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        if code == 47, flags == .maskAlternate {  // ⌥.
            // Held down, the key repeats: one press is one switch.
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return .drop }
            typer.reset()
            // Switch here at once, so the next key does not wait for the main thread.
            settings.vietnamese.toggle()
            typer.vietnamese = layoutSelected && settings.vietnamese
            // The main thread records the choice for the application it was made in: by the
            // time it runs, another one may have come to the front.
            let app = settings.app
            let vietnamese = settings.vietnamese
            DispatchQueue.main.async { Modes.shared.set(vietnamese: vietnamese, for: app) }
            return .drop
        }
        // A held key repeating: let it through as it is ("aaaa", not "âaa"), and forget the word.
        if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
            typer.reset()
            return .pass
        }
        let key: Key
        // The text of the event was read whole (always, for a key pressed on the keyboard).
        var whole = true
        if !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty {
            key = .shortcut
        } else if code == 51 {
            key = .backspace
        } else if Self.ending.contains(code) {
            key = .other
        } else {
            key = withUnsafeTemporaryAllocation(of: UniChar.self, capacity: Self.textUnits) { chars in
                var length = 0
                event.keyboardGetUnicodeString(
                    maxStringLength: Self.textUnits, actualStringLength: &length, unicodeString: chars.baseAddress)
                // The length reported stops at the buffer: a full buffer may hold only the
                // beginning of the text.
                length = min(length, Self.textUnits)
                whole = length < Self.textUnits
                return .text(String(decoding: UnsafeBufferPointer(start: chars.baseAddress, count: length), as: UTF16.self))
            }
        }

        let edit = typer.handle(key)
        if settings.logging, typer.vietnamese {
            Log.shared.write(key: key, edit: edit, shown: typer.shown, app: settings.app)
        }
        // Text longer than was read: what is before the cursor is no longer known.
        if !whole { typer.reset() }
        switch edit {
        case .pass:
            return .pass
        case .replace(var delete, var insert, let thenPass):
            // The same order OpenKey uses (with its "fix recommend browser" option on): an empty
            // character first, so a suggestion box cannot take the first backspace; then the
            // backspaces; then the new text in one event. Terminals and editors have no such
            // box, so there it is two events fewer per fix.
            var events: [CGEvent] = []
            var ok = true
            if delete > 0, settings.spacer {
                ok = ok && addText("\u{202F}", to: &events)
                delete += 1
            }
            events.reserveCapacity(events.count + 2 * delete + 4)
            for _ in 0..<delete { ok = ok && addKey(Self.backspaceKey, flags: nil, to: &events) }
            var control = false
            var again = false
            if thenPass {
                if !whole {
                    again = true
                } else if case .text(let s) = key, !s.isEmpty, s.unicodeScalars.allSatisfy({ $0.value >= 0x20 }) {
                    insert += s
                } else {
                    control = true
                }
            }
            ok = ok && addText(insert, to: &events)
            if control {
                // Return, Tab, an arrow: sent after the fix, as a key of its own.
                ok = ok && addKey(CGKeyCode(code), flags: event.flags, to: &events)
            }
            if again {
                // Text that was not read whole cannot be typed again from what was read: the
                // event itself is sent after the fix, as it came.
                if let copy = event.copy() {
                    copy.setIntegerValueField(.eventSourceUserData, value: Self.marker)
                    events.append(copy)
                } else {
                    ok = false
                }
            }
            // Every event is made before any is sent: if one cannot be made, nothing is changed
            // on screen, the key goes through as typed, and the word is forgotten.
            guard ok else {
                typer.reset()
                return .pass
            }
            return .post(events)
        }
    }

    /// Unicode text, at most 16 UTF-16 units per event (as OpenKey does).
    private func addText(_ text: String, to events: inout [CGEvent]) -> Bool {
        var units = Array(text.utf16)[...]
        while !units.isEmpty {
            let chunk = Array(units.prefix(16))
            units = units.dropFirst(chunk.count)
            guard let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else { return false }
            for e in [down, up] {
                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
                e.setIntegerValueField(.eventSourceUserData, value: Self.marker)
            }
            events.append(down)
            events.append(up)
        }
        return true
    }

    /// A key press and release; flags left as the event source makes them unless given.
    private func addKey(_ key: CGKeyCode, flags: CGEventFlags?, to events: inout [CGEvent]) -> Bool {
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        else { return false }
        for e in [down, up] {
            if let flags { e.flags = flags }
            e.setIntegerValueField(.eventSourceUserData, value: Self.marker)
        }
        events.append(down)
        events.append(up)
        return true
    }
}
