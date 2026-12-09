import CoreGraphics
import DauEngine
import Foundation

extension Typist {
    /// `Dau --bench [rounds]`: the time one key takes inside Dấu, from the event arriving to
    /// the events to send being ready, on key events like the keyboard's. No tap is made and
    /// nothing is sent, so it is safe next to a running copy. What macOS takes to hand the
    /// event to Dấu and on to the application is not in it.
    ///
    /// It also checks the events themselves: typed into an empty field, they must leave the
    /// text the engine says is on screen.
    static func bench(rounds: Int) -> Bool {
        let text =
            "Tooi muoons gox tieengs Vieejt thaatj nhanh vaf chinhs xacs, khoong bij nuoots chuwx hay nuoots daaus. Nguowif dduwowngf thuowr khuyur chuyeenj quyeets giwx gifn. git commit test data status "
        let source = CGEventSource(stateID: .privateState)
        let events = text.compactMap { keyEvent(for: $0, source: source) }
        guard events.count == text.count else {
            print("could not make key events")
            return false
        }
        var good = true
        for (name, spacer) in [("terminals and editors", false), ("other applications", true)] {
            let typist = Typist()
            var settings = Settings()
            settings.spacer = spacer
            typist.update(settings, reset: true)

            // What the events leave on screen, against the engine alone.
            var screen: [Character] = []
            for (c, e) in zip(text, events) { apply(typist.plan(.keyDown, e), typed: c, to: &screen) }
            var engine = DirectTyper()
            var expected: [Character] = []
            for c in text {
                switch engine.handle(.text(String(c))) {
                case .pass: expected.append(c)
                case .replace(let n, let s, let thenPass):
                    expected.removeLast(min(n, expected.count))
                    expected += Array(s)
                    if thenPass { expected.append(c) }
                }
            }
            let same = screen == expected
            good = good && same

            var passed: [UInt64] = []
            var fixed: [UInt64] = []
            var sent = 0
            for _ in 0..<rounds {
                typist.reset()
                for e in events {
                    let start = DispatchTime.now().uptimeNanoseconds
                    let plan = typist.plan(.keyDown, e)
                    var posted = -1
                    if case .post(let out) = plan { posted = out.count }
                    // The events are freed here, as they are when the real handler returns.
                    let took = DispatchTime.now().uptimeNanoseconds - start
                    if posted < 0 {
                        passed.append(took)
                    } else {
                        fixed.append(took)
                        sent += posted
                    }
                }
            }
            passed.sort()
            fixed.sort()
            func at(_ s: [UInt64], _ q: Double) -> Double { s.isEmpty ? 0 : Double(s[Int(q * Double(s.count - 1))]) / 1000 }
            let all = passed.count + fixed.count
            let mean = Double(passed.reduce(0, +) + fixed.reduce(0, +)) / Double(max(all, 1)) / 1000
            print("\(name): \(all) keys, mean \(String(format: "%.2f", mean)) µs")
            print(String(format: "  %d keys let through: median %.2f µs, p99 %.1f µs", passed.count, at(passed, 0.5), at(passed, 0.99)))
            print(
                String(
                    format: "  %d keys that change the word: median %.2f µs, p99 %.1f µs, %.1f events sent each",
                    fixed.count, at(fixed, 0.5), at(fixed, 0.99), Double(sent) / Double(max(fixed.count, 1))))
            print("  events leave on screen what the engine expects: \(same ? "yes" : "NO")")
            if !same {
                print("    screen:   \(String(screen))")
                print("    expected: \(String(expected))")
            }
        }

        // Text put in by another tool, longer than is read from one event, arriving while a
        // word waits to be written as typed ("tét" → "test"): all of it must still arrive.
        let typist = Typist()
        var settings = Settings()
        settings.spacer = false
        typist.update(settings, reset: true)
        var screen: [Character] = []
        for c in "test" {
            if let e = keyEvent(for: c, source: source) { apply(typist.plan(.keyDown, e), typed: c, to: &screen) }
        }
        let long = String(repeating: "dài ", count: 10)
        if let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true) {
            let units = Array(long.utf16)
            e.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            apply(typist.plan(.keyDown, e), typed: nil, event: e, to: &screen)
        }
        let whole = String(screen) == "test" + long
        good = good && whole
        print("text of \(long.utf16.count) units from another tool after an unfinished word arrives whole: \(whole ? "yes" : "NO (\(String(screen)))")")
        return good
    }

    /// A key-down event for a character of the US layout, carrying that character as the
    /// keyboard's own events do.
    private static func keyEvent(for c: Character, source: CGEventSource?) -> CGEvent? {
        let codes: [Character: CGKeyCode] = [
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11,
            "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35,
            "l": 37, "j": 38, "k": 40, "n": 45, "m": 46, " ": 49, ",": 43, ".": 47,
        ]
        guard let code = codes[Character(c.lowercased())],
            let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true)
        else { return nil }
        let units = Array(String(c).utf16)
        e.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        if c.isUppercase { e.flags = .maskShift }
        return e
    }

    /// What a text field would hold after the plan for one key.
    private static func apply(_ plan: Plan, typed: Character?, event: CGEvent? = nil, to screen: inout [Character]) {
        func text(of e: CGEvent) -> String {
            var length = 0
            var chars = [UniChar](repeating: 0, count: 64)
            e.keyboardGetUnicodeString(maxStringLength: chars.count, actualStringLength: &length, unicodeString: &chars)
            return String(utf16CodeUnits: chars, count: min(length, chars.count))
        }
        switch plan {
        case .pass:
            if let typed { screen.append(typed) } else if let event { screen += Array(text(of: event)) }
        case .drop:
            break
        case .post(let events):
            for e in events where e.type == .keyDown {
                if e.getIntegerValueField(.keyboardEventKeycode) == Int64(backspaceKey) {
                    if !screen.isEmpty { screen.removeLast() }
                } else {
                    screen += Array(text(of: e))
                }
            }
        }
    }
}
