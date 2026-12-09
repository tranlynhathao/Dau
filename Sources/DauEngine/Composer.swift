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
    /// The text is a whole Vietnamese syllable (worked out when asked: only word ends need it).
    public var complete: Bool { !literal && !keys.isEmpty && telex.finish(state, checkComplete: true).complete }
    /// Longer than any Vietnamese syllable can be typed (an identifier, a URL): typed as is.
    public static let longest = 16
    /// Past this many keys the word can neither take a mark nor be on the English list: nothing
    /// about it can change any more, and `DirectTyper` stops keeping it.
    public var limit: Int { max(Self.longest, english.longest) }
    /// The word as it was taken up again, when Telex would not have written it that way: an
    /// English word put back as typed ("as", "test"). Typing the same keys over it a second
    /// time asks for the other reading, and gets it.
    public private(set) var putBack: String?
    /// Letters of the word taken up again have been deleted since: what is typed now is typed
    /// over it, not added to it.
    private var cutInto = false
    /// The word taken up again was written as typed for want of a tone ("vieet"): once its keys
    /// make a whole syllable it is Vietnamese after all ("vieet", "j" → "việt"), as the same
    /// keys typed afresh would be.
    private var awaitsTone = false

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

    /// What is written when the word ends, and the language it shows.
    ///
    /// A word on the English list is written as typed ("pass", not "pas"). When its keys also
    /// make a whole Vietnamese syllable ("has" / "há", "is" / "í"), the words before it decide:
    /// English after English, Vietnamese after Vietnamese. With nothing before it, most such
    /// words are English and a few common Vietnamese ones ("á", "há", "hí") stay Vietnamese.
    /// A name or a term ("harness", "test") is not English prose: after it the everyday
    /// Vietnamese words ("á", "ít") stay Vietnamese, the others ("is", "has") turn English.
    ///
    ///
    /// Either guess can be undone. Doubling the tone key always gives the English word
    /// ("hass" → "has"). Going back into a word that was written as English, deleting into it
    /// and typing the same keys again gives the Vietnamese one ("as", backspace, "s" → "á").
    public func commit(after context: Language) -> (text: String, language: Language) {
        let word = String(typed)
        let end = literal || keys.isEmpty ? nil : telex.finish(state, checkComplete: true)
        var written = text
        if end?.looksForeign == true {
            // Closed by c, ch, p or t, no tone came, and only doubled vowels made its marks:
            // the keys are the word ("deep", "root"), not what Telex showed ("dêp", "rôt").
            written = word
        } else if english.contains(word) {
            let again = cutInto && putBack?.lowercased() == word.lowercased()
            if end?.complete != true || (!again && english.prefersEnglish(word, after: context)) { written = word }
        }
        // Written exactly as its keys: what Telex makes of the text is what it made of the keys.
        let known = !literal && written.utf8.elementsEqual(word.utf8) ? end : nil
        return (written, language(of: written, after: context, typedAgain: known))
    }

    /// The language a written word shows, after words in `context`. It reads the text alone, so
    /// the words before the cursor can be read again after a backspace.
    public func language(of written: String, after context: Language) -> Language {
        language(of: written, after: context, typedAgain: nil)
    }

    /// `typedAgain` is what Telex makes of the text typed as keys, when the caller has it.
    private func language(of written: String, after context: Language, typedAgain known: Telex.Result?) -> Language {
        if written.utf8.contains(where: { $0 > 0x7F }) { return .vietnamese }
        let w = written.lowercased()
        if EnglishWords.grammar.contains(w) || EnglishWords.englishCues.contains(w) { return .english }
        // A term keeps English prose going ("it works as") and starts none ("cái harness á").
        let afterTerm: Language = context == .english ? .english : .term
        if written.count > Self.longest || english.contains(w) { return afterTerm }
        // A plain word: Vietnamese without marks ("a", "con") says nothing; anything else is a
        // name or a term.
        let typedAgain = known ?? telex.compose(Array(written))
        return typedAgain.complete && typedAgain.text == written ? context : afterTerm
    }

    /// What is written when the word ends, with nothing known before it.
    public var committed: String { commit(after: .unknown).text }

    public mutating func type(_ c: Character) {
        typed.append(c)
        keys.append(c)
        if literal {
            if awaitsTone {
                var fresh = Telex.State()
                for k in keys { telex.step(&fresh, k) }
                let result = telex.finish(fresh, checkComplete: true)
                if result.complete {
                    state = fresh
                    text = result.text
                    literal = false
                    awaitsTone = false
                    return
                }
            }
            text.append(c)
            return
        }
        if keys.count > Self.longest {
            // Show the keys as typed from here on.
            text = String(typed)
            keys = typed
            literal = true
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
        defer {
            typed = keys
            if let putBack, keys.count < putBack.count { cutInto = true }
        }
        if literal {
            keys.removeLast()
            take(String(keys))
            return
        }
        let result = telex.compose(keys)
        if !result.transformed {
            keys.removeLast()
            refresh()
            return
        }
        take(String(result.text.dropLast()))
    }

    /// Picks up a word already written, to go on typing it (a backspace back into it):
    /// "a" then "s" gives "á". A word Telex would not type back the same way stays as it is.
    public mutating func resume(_ word: String) {
        take(word)
        putBack = literal ? word : nil
        cutInto = false
        awaitsTone = literal && telex.compose(Array(word)).looksForeign
    }

    /// The word is now `word`, as if it had been typed that far; `putBack` is kept.
    private mutating func take(_ word: String) {
        clear()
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
        clear()
        putBack = nil
        cutInto = false
        awaitsTone = false
    }

    private mutating func clear() {
        // The next word is about as long as this one: keep the room it took.
        keys.removeAll(keepingCapacity: true)
        typed.removeAll(keepingCapacity: true)
        literal = false
        text = ""
        state.clear()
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
