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
        /// The text ends in c, ch, p or t with no tone, which no Vietnamese syllable does, and
        /// its marks all came from doubled vowels: the keys may spell a foreign word ("deep").
        public var looksForeign = false
    }

    /// The tone a key gives: s f r x j.
    static func tone(for key: UInt8) -> Tone? {
        switch key {
        case UInt8(ascii: "s"): return .sac
        case UInt8(ascii: "f"): return .huyen
        case UInt8(ascii: "r"): return .hoi
        case UInt8(ascii: "x"): return .nga
        case UInt8(ascii: "j"): return .nang
        default: return nil
        }
    }

    /// The word so far, key by key: the letters with their marks, the tone, whether a mark was
    /// cancelled. Typing a key is one `step`, so a word costs one step per key, not a rerun.
    public struct State: Sendable {
        var l: [Letter] = []
        var tone = Tone.none
        var escaped = false
        /// The keys as typed, for showing a word that is not Vietnamese.
        var raw = ""
        /// The text of the letters that are not a…z (`Letter.code` 0), in order.
        var others: [String] = []
        /// The letters and tone are Vietnamese so far (`Spelling.plausible`): worked out once,
        /// by the step that made them, for the next key and for `finish`. Not kept up once
        /// `escaped`, where nothing asks.
        var plausible = true
        public init() {}

        /// Back to no keys, keeping the room the last word took.
        mutating func clear() {
            l.removeAll(keepingCapacity: true)
            tone = .none
            escaped = false
            raw.removeAll(keepingCapacity: true)
            others.removeAll(keepingCapacity: true)
            plausible = true
        }
    }

    public func compose(_ keys: [Character]) -> Result {
        var s = State()
        for k in keys { step(&s, k) }
        return finish(s, checkComplete: true)
    }

    public func step(_ s: inout State, _ k: Character) {
        s.raw.append(k)
        // The key as a lowercase letter a…z and whether it was a capital; code 0 for anything
        // else, with the text it is written as.
        var code: UInt8 = 0
        var up = false
        var other = ""
        if let v = k.asciiValue {
            if v >= Letter.a, v <= Letter.z {
                code = v
            } else if v >= UInt8(ascii: "A"), v <= UInt8(ascii: "Z") {
                code = v + 32
                up = true
            } else {
                other = String(k)
            }
        } else {
            // Outside ASCII, Unicode says what the lowercase letter is (the Kelvin sign is a k).
            let lower = Character(k.lowercased())
            up = k.isUppercase
            if let v = lower.asciiValue, v >= Letter.a, v <= Letter.z {
                code = v
            } else if lower == "đ" {
                // The letter itself, from a keyboard that has it: an initial like any other,
                // but not a key Telex works on.
                code = Plain.dStroke
            } else {
                other = up ? String(lower).uppercased() : String(lower)
            }
        }
        let letter = Letter(code: code, upper: up)
        func literal() {
            s.l.append(letter)
            if code == 0 { s.others.append(other) }
        }

        // A word that is not Vietnamese (so far) is typed as is: no marks, no tones, and no
        // doubled key taken as a cancel ("class" stays "class").
        if s.escaped || !letter.isKey || !s.plausible {
            literal()
            if !s.escaped { s.plausible = Spelling.plausible(s.l, tone: s.tone) }
            return
        }
        // A key that would add a mark or tone is typed as a plain letter instead when the
        // mark makes the word impossible and the plain letter does not ("ngoao", "ngoẻo").
        if modifies(code) {
            var tryL = s.l
            var tryTone = s.tone
            if apply(code, &tryL, &tryTone) {
                let fits = Spelling.plausible(tryL, tone: tryTone)
                if !fits {
                    var plainL = s.l
                    plainL.append(Letter(code: code, upper: up))
                    if Spelling.plausible(plainL, tone: s.tone) {
                        s.l = plainL
                        s.plausible = true
                        return
                    }
                }
                // The key does what was tried.
                s.l = tryL
                s.tone = tryTone
                s.plausible = fits
                return
            }
        }
        // What is left: a key that cancels a mark, or adds nothing to the letters there are.
        defer { if !s.escaped { s.plausible = Spelling.plausible(s.l, tone: s.tone) } }
        if let t = Self.tone(for: code), toneFits(s.l) {
            if s.tone == t {
                s.tone = .none
                literal()
                s.escaped = true
            } else {
                s.tone = t
            }
            return
        }
        if code == Letter.z, s.tone != .none {
            s.tone = .none
            return
        }
        if code == Letter.w {
            switch applyW(&s.l) {
            case .applied: return
            case .cancelled(let wasW):
                if !wasW { literal() }
                s.escaped = true
                return
            case .none:
                let typedSoFar = Plain.pack(s.l, 0..<s.l.count)
                if (!s.l.contains(where: \.isVowel) && Spelling.initialCodes.contains(typedSoFar))
                    || typedSoFar == Self.gi
                {
                    s.l.append(Letter(code: Letter.u, upper: up, mark: .horn, fromW: true))
                    return
                }
            }
        }
        if code == Letter.a || code == Letter.e || code == Letter.o {
            switch applyHat(&s.l, code) {
            case .applied: return
            case .cancelled:
                literal()
                s.escaped = true
                return
            case .none: break
            }
        }
        if code == Letter.d, let first = s.l.first, first.code == Letter.d {
            if first.stroke {
                s.l[0].stroke = false
                literal()
                s.escaped = true
            } else {
                s.l[0].stroke = true
            }
            return
        }
        literal()
    }

    private static let gi = Plain.pack("gi")

    /// The word for the keys so far. `checkComplete` also works out `Result.complete`, which
    /// is needed only when the word ends, so typing skips it.
    public func finish(_ s: State, checkComplete: Bool = false) -> Result {
        if s.escaped {
            return Result(
                text: Spelling.render(s.l, others: s.others, tone: .none, style: orthography),
                transformed: true, escaped: true)
        }
        // ư then o is always ươ: "thw" + "ong" is "thương", "twoi" is "tươi".
        var l = s.l
        var fits = s.plausible
        var horned = false
        var i = 0
        while i + 1 < l.count {
            if l[i].code == Letter.u, l[i].mark == .horn, l[i + 1].code == Letter.o, l[i + 1].mark == .none {
                l[i + 1].mark = .horn
                l[i + 1].autoHorn = true
                horned = true
            }
            i += 1
        }
        if horned { fits = Spelling.plausible(l, tone: s.tone) }
        guard fits else {
            return Result(text: s.raw, transformed: false, escaped: false)
        }
        let text = Spelling.render(l, others: s.others, tone: s.tone, style: orthography)
        return Result(
            text: text, transformed: text != s.raw, escaped: false,
            complete: checkComplete && Spelling.complete(l, tone: s.tone),
            looksForeign: checkComplete && Spelling.looksForeign(l, tone: s.tone))
    }

    private func modifies(_ k: UInt8) -> Bool {
        switch k {
        case UInt8(ascii: "s"), UInt8(ascii: "f"), UInt8(ascii: "r"), UInt8(ascii: "x"), UInt8(ascii: "j"),
            Letter.a, Letter.e, Letter.o, Letter.w, Letter.d, Letter.z:
            return true
        default:
            return false
        }
    }

    /// The change a modifier key makes, tried on copies; false when the key cancels a mark or
    /// adds nothing.
    private func apply(_ k: UInt8, _ l: inout [Letter], _ tone: inout Tone) -> Bool {
        if let t = Self.tone(for: k) {
            guard toneFits(l), tone != t else { return false }
            tone = t
            return true
        }
        switch k {
        case Letter.w:
            if case .applied = applyW(&l) { return true }
            return false
        case Letter.a, Letter.e, Letter.o:
            if case .applied = applyHat(&l, k) { return true }
            return false
        case Letter.d:
            guard let first = l.first, first.code == Letter.d, !first.stroke else { return false }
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
        if let i = v.firstIndex(where: { l[$0].code == Letter.u }), i + 1 < v.count,
            l[v[i + 1]].code == Letter.o
        {
            targets = [(v[i], .horn), (v[i + 1], .horn)]
        } else if v.contains(where: { l[$0].code == Letter.o }),
            let a = v.first(where: { l[$0].code == Letter.a })
        {
            targets = [(a, .breve)]
        } else if let u = v.first(where: { l[$0].code == Letter.u }) {
            targets = [(u, .horn)]
        } else if let o = v.last(where: { l[$0].code == Letter.o }) {
            targets = [(o, .horn)]
        } else if let a = v.last(where: { l[$0].code == Letter.a }) {
            targets = [(a, .breve)]
        }
        guard !targets.isEmpty else { return .none }
        if targets.allSatisfy({ l[$0.0].mark == $0.1 }) {
            if targets.count == 1, l[targets[0].0].fromW {
                // A lone "w" made this ư: "ww" is a plain w.
                let i = targets[0].0
                l[i] = Letter(code: Letter.w, upper: l[i].upper)
                return .cancelled(wasW: true)
            }
            for (i, _) in targets { l[i].mark = .none }
            return .cancelled(wasW: false)
        }
        for (i, m) in targets { l[i].mark = m }
        return .applied
    }

    /// aa ee oo: the circumflex on that vowel; pressed again it comes off.
    private func applyHat(_ l: inout [Letter], _ base: UInt8) -> Applied {
        guard let i = vowelIndices(l).last(where: { l[$0].code == base }) else { return .none }
        if l[i].mark == .hat {
            l[i].mark = .none
            return .cancelled(wasW: false)
        }
        l[i].mark = .hat
        return .applied
    }
}
