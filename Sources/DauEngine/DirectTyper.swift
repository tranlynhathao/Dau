import Foundation

/// A key press, as far as typing is concerned.
public enum Key: Equatable, Sendable {
    /// What the key types, with no ⌘, ⌃ or ⌥ held.
    case text(String)
    case backspace
    /// Return, Tab, Escape, arrows, function keys: they end the word and do their own job.
    case other
    /// A key with ⌘, ⌃ or ⌥: a shortcut, not text.
    case shortcut
}

/// What to do with a key press.
public enum Edit: Equatable, Sendable {
    /// Let the key through untouched: the application types it itself.
    case pass
    /// Delete `delete` characters before the cursor and type `insert`; then let the key through
    /// if `thenPass`, otherwise drop it.
    case replace(delete: Int, insert: String, thenPass: Bool)
}

/// Typing straight into the application, the way OpenKey does: letters appear as typed, and
/// when a key changes the word ("tieng" + "s"), only the part that differs is deleted and typed
/// again. No marked text, so nothing is underlined.
public struct DirectTyper: Sendable {
    public var composer: Composer
    public var vietnamese: Bool
    /// What the application has for the current word, as far as we know.
    public private(set) var shown = ""
    /// Text typed before the current word since the last reset (click, arrow, Return…), so a
    /// backspace back into an earlier word can pick it up again.
    public private(set) var before: [Character] = []
    /// The language of the words just written, to settle words that are both English and
    /// Vietnamese ("is" / "í").
    public private(set) var language = Language.unknown
    static let memory = 256

    /// Everything we know is before the cursor.
    public var line: String { String(before) + shown }

    public init(composer: Composer = Composer(), vietnamese: Bool = true) {
        self.composer = composer
        self.vietnamese = vietnamese
    }

    public mutating func handle(_ key: Key) -> Edit {
        guard vietnamese else {
            reset()
            return .pass
        }
        switch key {
        case .text(let s):
            if s.count == 1, let c = s.first, c.isASCII, c.isLetter {
                composer.type(c)
                return show(composer.text, typed: s)
            }
            let edit = endWord()
            before += Array(s)
            if before.count > Self.memory { before.removeFirst(before.count - Self.memory) }
            return edit
        case .backspace:
            guard !composer.isEmpty else {
                shown = ""
                if !before.isEmpty {
                    before.removeLast()
                    resumeWord()
                }
                return .pass
            }
            composer.backspace()
            let expected = String(shown.dropLast())
            let now = composer.text
            if now == expected {
                shown = now
                return .pass
            }
            return show(now, typed: nil)
        case .other:
            let edit = endWord()
            before = []
            language = .unknown
            return edit
        case .shortcut:
            reset()
            return .pass
        }
    }

    /// Forget the word: the cursor moved, the window changed, a click.
    public mutating func reset() {
        composer.reset()
        shown = ""
        before = []
        language = .unknown
    }

    /// After a backspace: if the cursor is now at the end of a word, take that word up again.
    private mutating func resumeWord() {
        var start = before.count
        while start > 0, before[start - 1].isLetter { start -= 1 }
        guard start < before.count else { return }
        let word = String(before[start...])
        before.removeSubrange(start...)
        composer.resume(word)
        shown = composer.text
    }

    private mutating func show(_ text: String, typed: String?) -> Edit {
        let (delete, insert) = Self.diff(shown, text)
        shown = text
        if delete == 0, let typed, insert == typed { return .pass }
        if delete == 0, insert.isEmpty { return .replace(delete: 0, insert: "", thenPass: false) }
        return .replace(delete: delete, insert: insert, thenPass: false)
    }

    /// The word ends: write an English word as typed ("tét" → "test"), then let the key through.
    private mutating func endWord() -> Edit {
        var final = ""
        if !composer.isEmpty {
            (final, language) = composer.commit(after: language)
        }
        let old = shown
        before += Array(final)
        composer.reset()
        shown = ""
        guard !final.isEmpty, final != old else { return .pass }
        let (delete, insert) = Self.diff(old, final)
        return .replace(delete: delete, insert: insert, thenPass: true)
    }

    /// Characters to delete from the end of `old`, and text to type, to turn it into `new`.
    public static func diff(_ old: String, _ new: String) -> (Int, String) {
        let a = Array(old)
        let b = Array(new)
        var i = 0
        while i < a.count, i < b.count, a[i] == b[i] { i += 1 }
        return (a.count - i, String(b[i...]))
    }
}
