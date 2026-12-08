import Foundation

/// The word being typed: its keys, what they show, and what is written when it ends.
public struct Composer: Sendable {
    public var telex: Telex { didSet { refresh() } }
    public var english: EnglishWords
    /// Keys of the word so far. In literal mode they are the text itself.
    public private(set) var keys: [Character] = []
    /// The word is no longer worked on by Telex (after a cancelled mark, or a backspace into it).
    public private(set) var literal = false
    /// Every key typed for the word, for telling English words apart ("pass" shows "pas"
    /// once the second s cancels the tone, and is written "pass").
    public private(set) var typed: [Character] = []

    /// What is shown while typing: worked out once per key, when the keys change.
    public private(set) var text = ""
    /// Telex's state after `keys` (when not literal), so the next key is one step.
    private var state = Telex.State()

    public init(telex: Telex = Telex(), english: EnglishWords = EnglishWords()) {
        self.telex = telex
        self.english = english
    }

    public var isEmpty: Bool { keys.isEmpty }

    private mutating func refresh() {
        if literal {
            text = String(keys)
            return
        }
        state = Telex.State()
        for k in keys { telex.step(&state, k) }
        text = telex.finish(state).text
    }

    /// What is written when the word ends: the keys themselves for a known English word.
    public var committed: String {
        if english.contains(String(typed)) { return String(typed) }
        return text
    }

    public mutating func type(_ c: Character) {
        typed.append(c)
        keys.append(c)
        if literal {
            text.append(c)
            return
        }
        telex.step(&state, c)
        let result = telex.finish(state)
        text = result.text
        if result.escaped {
            // Keep what is shown, and stop changing it.
            keys = Array(result.text)
            literal = true
        }
    }

    /// Takes off the last letter shown, as a text field would. What is left is taken up again
    /// as if typed fresh, so a word kept as typed ("ass" → "as") can take marks again once the
    /// mistake is gone: "as", backspace, "s" gives "á".
    public mutating func backspace() {
        guard !keys.isEmpty else { return }
        defer { typed = keys }
        if literal {
            keys.removeLast()
            resume(String(keys))
            return
        }
        let result = telex.compose(keys)
        if !result.transformed {
            keys.removeLast()
            refresh()
            return
        }
        resume(String(result.text.dropLast()))
    }

    /// Picks up a word already written, to go on typing it (a backspace back into it):
    /// "a" then "s" gives "á". A word Telex would not type back the same way stays as it is.
    public mutating func resume(_ word: String) {
        reset()
        guard !word.isEmpty else { return }
        let again = Self.keys(for: word)
        var fresh = Telex.State()
        for k in again { telex.step(&fresh, k) }
        let result = telex.finish(fresh)
        if result.text == word, !result.escaped {
            keys = again
            state = fresh
        } else {
            keys = Array(word)
            literal = true
        }
        typed = keys
        text = word
    }

    public mutating func reset() {
        keys = []
        typed = []
        literal = false
        text = ""
        state = Telex.State()
    }

    /// Telex keys that type `text`: "tiếng" → "tieengs".
    public static func keys(for text: String) -> [Character] {
        var out: [Character] = []
        var tone: Character?
        for ch in text {
            let decomposed = String(ch).decomposedStringWithCanonicalMapping
            var base = ""
            for scalar in decomposed.unicodeScalars {
                switch scalar.value {
                case 0x0301: tone = "s"
                case 0x0300: tone = "f"
                case 0x0309: tone = "r"
                case 0x0303: tone = "x"
                case 0x0323: tone = "j"
                default: base.unicodeScalars.append(scalar)
                }
            }
            let upper = base != base.lowercased()
            let lower = base.lowercased().precomposedStringWithCanonicalMapping
            let spelled: String
            switch lower {
            case "â": spelled = "aa"
            case "ă": spelled = "aw"
            case "ê": spelled = "ee"
            case "ô": spelled = "oo"
            case "ơ": spelled = "ow"
            case "ư": spelled = "uw"
            case "đ": spelled = "dd"
            case "a\u{0302}": spelled = "aa"
            case "a\u{0306}": spelled = "aw"
            case "e\u{0302}": spelled = "ee"
            case "o\u{0302}": spelled = "oo"
            case "o\u{031B}": spelled = "ow"
            case "u\u{031B}": spelled = "uw"
            default: spelled = lower
            }
            out += Array(upper ? spelled.uppercased() : spelled)
        }
        if let tone { out.append(tone) }
        return out
    }
}
