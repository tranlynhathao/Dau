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
    /// The language of the words in `before`, to settle words that are both English and
    /// Vietnamese ("is" / "í").
    public private(set) var language = Language.unknown
    /// The letters being typed have run on past any word Dấu works on (an identifier, a hash):
    /// they go straight through until something else is typed, and are kept only in `before`.
    public private(set) var passing = false
    /// `before` has lost its beginning: its first letters may be the end of a longer word.
    public private(set) var cut = false
    /// How much text before the cursor is kept. With `Composer.limit` it bounds the memory and
    /// the work per key, however long the text typed.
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
            if let c = Self.letter(s) {
                if passing {
                    remember(c)
                    return .pass
                }
                composer.type(c)
                let edit = show(composer.text, typed: s)
                if composer.typed.count > composer.limit { letGo() }
                return edit
            }
            passing = false
            let edit = endWord()
            remember(s)
            return edit
        case .backspace:
            guard !composer.isEmpty else {
                shown = ""
                passing = false
                if !before.isEmpty {
                    before.removeLast()
                    resumeWord()
                }
                // Deleted further back than is remembered: what is before the cursor is not
                // known, so letters typed onto it are left alone.
                if cut, before.isEmpty, composer.isEmpty { passing = true }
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
            forget()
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
        forget()
    }

    /// Nothing is known about the text before the cursor any more.
    private mutating func forget() {
        before = []
        language = .unknown
        passing = false
        cut = false
    }

    /// The key's letter when it types one letter a…z or A…Z and nothing else: the only keys a
    /// word is made of. Read from the bytes, since every key press asks.
    static func letter(_ s: String) -> Character? {
        let bytes = s.utf8
        guard bytes.count == 1, let b = bytes.first else { return nil }
        let lower = b | 0x20
        guard lower >= UInt8(ascii: "a"), lower <= UInt8(ascii: "z") else { return nil }
        return Character(UnicodeScalar(b))
    }

    /// Keeps text that is now before the current word, up to `memory` characters.
    private mutating func remember(_ text: String) {
        before.append(contentsOf: text)
        forgetOldest()
    }

    private mutating func remember(_ letter: Character) {
        before.append(letter)
        forgetOldest()
    }

    private mutating func forgetOldest() {
        if before.count > Self.memory {
            before.removeFirst(before.count - Self.memory)
            cut = true
        }
    }

    /// The word has outgrown anything Dấu works on: it stays as it stands, and the letters
    /// that follow go straight through.
    private mutating func letGo() {
        language = composer.language(of: shown, after: language)
        remember(shown)
        composer.reset()
        shown = ""
        passing = true
    }

    /// After a backspace: if the cursor is now at the end of a word, take that word up again,
    /// and read the language of the words before it from the text that is left.
    private mutating func resumeWord() {
        var start = before.count
        while start > 0, before[start - 1].isLetter { start -= 1 }
        let length = before.count - start
        guard length > 0 else { return }
        // Still too long to be a word, or its beginning is no longer known: leave it alone.
        if length > composer.limit || (start == 0 && cut) {
            passing = true
            return
        }
        let word = String(before[start...])
        before.removeSubrange(start...)
        composer.resume(word)
        shown = composer.text
        language = languageOfText()
    }

    /// The language shown by the words in `before`, read from the text itself: the same
    /// answer as `language` gives while typing forward, and still right after text is deleted
    /// ("it", three backspaces, "has" is "há" again).
    func languageOfText() -> Language {
        var language = Language.unknown
        var word = ""
        for c in before {
            if c.isLetter {
                word.append(c)
            } else if !word.isEmpty {
                language = composer.language(of: word, after: language)
                word = ""
            }
        }
        return word.isEmpty ? language : composer.language(of: word, after: language)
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
        remember(final)
        composer.reset()
        shown = ""
        guard !final.isEmpty, final != old else { return .pass }
        let (delete, insert) = Self.diff(old, final)
        return .replace(delete: delete, insert: insert, thenPass: true)
    }

    /// Characters to delete from the end of `old`, and text to type, to turn it into `new`.
    public static func diff(_ old: String, _ new: String) -> (Int, String) {
        if let quick = quickDiff(old, new) { return quick }
        return characterDiff(old, new)
    }

    /// The answer by definition: character by character, as a text field counts them, two
    /// spellings of one character ("é" in one piece or as e + ´) being the same character.
    static func characterDiff(_ old: String, _ new: String) -> (Int, String) {
        let a = Array(old)
        let b = Array(new)
        var i = 0
        while i < a.count, i < b.count, a[i] == b[i] { i += 1 }
        return (a.count - i, String(b[i...]))
    }

    /// The same answer read from the bytes, for text in which every code point is a character
    /// of its own and has one spelling only: printable ASCII, Latin-1, Latin Extended-A and -B
    /// and Latin Extended Additional, which is every letter Telex writes. Nil for any other
    /// text. (`DiffTests` checks both claims about these ranges against Unicode's own rules.)
    static func quickDiff(_ old: String, _ new: String) -> (Int, String)? {
        let answer: (Int, String)?? = old.utf8.withContiguousStorageIfAvailable { a in
            new.utf8.withContiguousStorageIfAvailable { b in
                guard plainLatin(a), plainLatin(b) else { return nil }
                var same = 0
                let shorter = min(a.count, b.count)
                while same < shorter, a[same] == b[same] { same += 1 }
                // A difference inside a code point: the whole code point differs.
                while same > 0, same < b.count, b[same] & 0xC0 == 0x80 { same -= 1 }
                var delete = 0
                var i = same
                while i < a.count {
                    if a[i] & 0xC0 != 0x80 { delete += 1 }
                    i += 1
                }
                let rest = UnsafeBufferPointer(rebasing: b[same...])
                return (delete, String(decoding: rest, as: UTF8.self))
            } ?? nil
        }
        return answer ?? nil
    }

    /// Every code point is U+0020…U+007E, U+00A0…U+024F or U+1E00…U+1EFF.
    private static func plainLatin(_ s: UnsafeBufferPointer<UInt8>) -> Bool {
        var i = 0
        let n = s.count
        while i < n {
            let b = s[i]
            if b < 0x80 {
                guard b >= 0x20, b != 0x7F else { return false }
                i += 1
            } else if b >= 0xC2, b <= 0xC9 {
                guard i + 1 < n else { return false }
                let next = s[i + 1]
                if b == 0xC2, next < 0xA0 { return false }
                if b == 0xC9, next > 0x8F { return false }
                i += 2
            } else if b == 0xE1 {
                guard i + 2 < n, s[i + 1] >= 0xB8, s[i + 1] <= 0xBB else { return false }
                i += 3
            } else {
                return false
            }
        }
        return true
    }
}
