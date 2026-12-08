import Foundation

/// Telex: the keys of one word in, the Vietnamese word out.
///
/// The word is worked out again from all its keys at every key press, so what is shown never
/// depends on the order of corrections, and a word that is not Vietnamese is shown as typed.
public struct Telex: Sendable {
    public var orthography: Orthography

    public init(orthography: Orthography = .old) {
        self.orthography = orthography
    }

    /// What a word's keys make.
    public struct Result: Equatable, Sendable {
        /// The text to show.
        public var text: String
        /// Whether Telex changed anything (marks, tone, đ): false means `text` is the keys.
        public var transformed: Bool
        /// A modifier key was pressed twice to cancel it: the rest of the word is typed as is.
        public var escaped: Bool
        /// The text is a whole Vietnamese syllable (not a start of one, not a foreign word).
        public var complete = false
    }

    static let toneKeys: [Character: Tone] = ["s": .sac, "f": .huyen, "r": .hoi, "x": .nga, "j": .nang]

    /// The word so far, key by key: the letters with their marks, the tone, whether a mark was
    /// cancelled. Typing a key is one `step`, so a word costs one step per key, not a rerun.
    public struct State: Sendable {
        var l: [Letter] = []
        var tone = Tone.none
        var escaped = false
        /// The keys as typed, for showing a word that is not Vietnamese.
        var raw = ""
        public init() {}
    }

    public func compose(_ keys: [Character]) -> Result {
        var s = State()
        for k in keys { step(&s, k) }
        return finish(s, checkComplete: true)
    }

    public func step(_ s: inout State, _ k: Character) {
        s.raw.append(k)
        var l = s.l
        var tone = s.tone
        var escaped = s.escaped
        defer {
            s.l = l
            s.tone = tone
            s.escaped = escaped
        }

        func literal(_ k: Character) {
            l.append(Letter(base: Character(k.lowercased()), upper: k.isUppercase))
        }

        do {
            let kl = Character(k.lowercased())
            let up = k.isUppercase
            // A word that is not Vietnamese (so far) is typed as is: no marks, no tones, and no
            // doubled key taken as a cancel ("class" stays "class").
            if escaped || !kl.isASCII || !kl.isLetter || !Spelling.plausible(l, tone: tone) {
                literal(k)
                return
            }
            // A key that would add a mark or tone is typed as a plain letter instead when the
            // mark makes the word impossible and the plain letter does not ("ngoao", "ngoẻo").
            let before = (l, tone)
            if modifies(kl), !escaped {
                var tryL = l
                var tryTone = tone
                let applied = apply(kl, up, &tryL, &tryTone)
                var plainL = l
                plainL.append(Letter(base: kl, upper: up))
                if applied, !Spelling.plausible(tryL, tone: tryTone),
                    Spelling.plausible(plainL, tone: tone)
                {
                    l = plainL
                    return
                }
                (l, tone) = before
            }
            if let t = Self.toneKeys[kl], toneFits(l) {
                if tone == t {
                    tone = .none
                    literal(k)
                    escaped = true
                } else {
                    tone = t
                }
                return
            }
            if kl == "z", tone != .none {
                tone = .none
                return
            }
            if kl == "w" {
                switch applyW(&l) {
                case .applied: return
                case .cancelled(let wasW):
                    if !wasW { literal(k) }
                    escaped = true
                    return
                case .none:
                    let typedSoFar = Spelling.text(l[...])
                    if (!l.contains(where: \.isVowel) && Spelling.initials.contains(typedSoFar))
                        || typedSoFar == "gi"
                    {
                        l.append(Letter(base: "u", upper: up, mark: .horn, fromW: true))
                        return
                    }
                }
            }
            if kl == "a" || kl == "e" || kl == "o" {
                switch applyHat(&l, kl) {
                case .applied: return
                case .cancelled:
                    literal(k)
                    escaped = true
                    return
                case .none: break
                }
            }
            if kl == "d", let first = l.first, first.base == "d" {
                if first.stroke {
                    l[0].stroke = false
                    literal(k)
                    escaped = true
                } else {
                    l[0].stroke = true
                }
                return
            }
            literal(k)
        }
    }

    /// The word for the keys so far. `checkComplete` also works out `Result.complete`, which
    /// is needed only when the word ends, so typing skips it.
    public func finish(_ s: State, checkComplete: Bool = false) -> Result {
        var l = s.l
        let tone = s.tone
        let escaped = s.escaped

        // ư then o is always ươ: "thw" + "ong" is "thương", "twoi" is "tươi".
        if !escaped {
            for i in l.indices.dropLast()
            where l[i].base == "u" && l[i].mark == .horn && l[i + 1].base == "o" && l[i + 1].mark == .none {
                l[i + 1].mark = .horn
                l[i + 1].autoHorn = true
            }
        }

        let raw = s.raw
        if escaped {
            return Result(text: Spelling.render(l, tone: .none, style: orthography), transformed: true, escaped: true)
        }
        guard Spelling.plausible(l, tone: tone) else {
            return Result(text: raw, transformed: false, escaped: false)
        }
        let text = Spelling.render(l, tone: tone, style: orthography)
        return Result(
            text: text, transformed: text != raw, escaped: false,
            complete: checkComplete && Spelling.complete(l, tone: tone))
    }

    private func modifies(_ k: Character) -> Bool {
        Self.toneKeys[k] != nil || "aeowdz".contains(k)
    }

    /// The change a modifier key makes, tried on copies; false when the key cancels a mark or
    /// adds nothing.
    private func apply(_ k: Character, _ up: Bool, _ l: inout [Letter], _ tone: inout Tone) -> Bool {
        if let t = Self.toneKeys[k] {
            guard toneFits(l), tone != t else { return false }
            tone = t
            return true
        }
        switch k {
        case "w":
            if case .applied = applyW(&l) { return true }
            return false
        case "a", "e", "o":
            if case .applied = applyHat(&l, k) { return true }
            return false
        case "d":
            guard let first = l.first, first.base == "d", !first.stroke else { return false }
            l[0].stroke = true
            return true
        default:
            return false
        }
    }

    /// A tone key sets a tone only once the word has a vowel that can carry it.
    private func toneFits(_ l: [Letter]) -> Bool {
        guard let p = Spelling.split(l) else { return false }
        return !p.nucleus.isEmpty
    }

    private enum Applied {
        case none
        case applied
        case cancelled(wasW: Bool)
    }

    /// The vowels "w" and the circumflex keys work on: the vowel group, or every vowel of a word
    /// that does not split.
    private func vowelIndices(_ l: [Letter]) -> [Int] {
        if let p = Spelling.split(l) { return Array(p.nucleus) }
        return l.indices.filter { l[$0].isVowel }
    }

    /// w: ươ, oă, ư, ơ or ă; pressed again on the same vowels it takes the mark off.
    private func applyW(_ l: inout [Letter]) -> Applied {
        let v = vowelIndices(l)
        guard !v.isEmpty else { return .none }
        var targets: [(Int, Mark)] = []
        if let i = v.firstIndex(where: { l[$0].base == "u" }), i + 1 < v.count,
            l[v[i + 1]].base == "o"
        {
            targets = [(v[i], .horn), (v[i + 1], .horn)]
        } else if v.contains(where: { l[$0].base == "o" }),
            let a = v.first(where: { l[$0].base == "a" })
        {
            targets = [(a, .breve)]
        } else if let u = v.first(where: { l[$0].base == "u" }) {
            targets = [(u, .horn)]
        } else if let o = v.last(where: { l[$0].base == "o" }) {
            targets = [(o, .horn)]
        } else if let a = v.last(where: { l[$0].base == "a" }) {
            targets = [(a, .breve)]
        }
        guard !targets.isEmpty else { return .none }
        if targets.allSatisfy({ l[$0.0].mark == $0.1 }) {
            if targets.count == 1, l[targets[0].0].fromW {
                // A lone "w" made this ư: "ww" is a plain w.
                let i = targets[0].0
                l[i] = Letter(base: "w", upper: l[i].upper)
                return .cancelled(wasW: true)
            }
            for (i, _) in targets { l[i].mark = .none }
            return .cancelled(wasW: false)
        }
        for (i, m) in targets { l[i].mark = m }
        return .applied
    }

    /// aa ee oo: the circumflex on that vowel; pressed again it comes off.
    private func applyHat(_ l: inout [Letter], _ base: Character) -> Applied {
        guard let i = vowelIndices(l).last(where: { l[$0].base == base }) else { return .none }
        if l[i].mark == .hat {
            l[i].mark = .none
            return .cancelled(wasW: false)
        }
        l[i].mark = .hat
        return .applied
    }
}
