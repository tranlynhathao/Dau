import Foundation

/// Tones, in Telex key order: s f r x j.
public enum Tone: Int, CaseIterable, Sendable {
    case none, sac, huyen, hoi, nga, nang

    /// The combining mark that writes the tone.
    var combining: String {
        switch self {
        case .none: return ""
        case .sac: return "\u{0301}"
        case .huyen: return "\u{0300}"
        case .hoi: return "\u{0309}"
        case .nga: return "\u{0303}"
        case .nang: return "\u{0323}"
        }
    }
}

/// What a vowel letter carries besides its tone.
enum Mark: Equatable, Sendable {
    case none
    case hat    // â ê ô
    case breve  // ă
    case horn   // ơ ư
}

/// One letter of the word being typed.
struct Letter: Equatable, Sendable {
    var base: Character  // lowercase a…z
    var upper: Bool
    var mark: Mark = .none
    var stroke = false  // đ
    /// An ư typed as a lone "w": pressed again it gives back "w".
    var fromW = false
    /// An ơ added because it follows ư ("thw" + "ong" is "thương"): kept as ươ even with
    /// nothing after it yet, since the word is still being typed.
    var autoHorn = false

    var isVowel: Bool { "aeiouy".contains(base) }

    /// The lowercase letter without its tone: a ă â đ ơ …
    var plain: Character {
        switch (base, mark) {
        case ("a", .hat): return "â"
        case ("a", .breve): return "ă"
        case ("e", .hat): return "ê"
        case ("o", .hat): return "ô"
        case ("o", .horn): return "ơ"
        case ("u", .horn): return "ư"
        case ("d", _) where stroke: return "đ"
        default: return base
        }
    }
}

/// Whether old (hòa, thủy) or new (hoà, thuỷ) tone placement is used.
public enum Orthography: Sendable {
    case old
    case modern
}

/// A word split as Vietnamese spelling sees it.
struct Parts {
    var initial: Range<Int>
    var nucleus: Range<Int>
    var final: Range<Int>
}

enum Spelling {
    static let initials: Set<String> = [
        "", "b", "c", "ch", "d", "đ", "g", "gh", "gi", "h", "k", "kh", "l", "m", "n", "ng", "ngh",
        "nh", "p", "ph", "qu", "r", "s", "t", "th", "tr", "v", "x",
    ]
    /// Initials and what can still grow into one ("q" before its "u").
    static let initialPrefixes: Set<String> = {
        var s = Set<String>()
        for i in initials { for n in 0...i.count { s.insert(String(i.prefix(n))) } }
        return s
    }()
    static let finals: Set<String> = ["", "c", "ch", "m", "n", "ng", "nh", "p", "t"]
    /// Finals after which only sắc and nặng are possible.
    static let stopFinals: Set<String> = ["c", "ch", "p", "t"]

    /// Vowel groups: open = may end the syllable, closed = may take a final consonant.
    static let nuclei: [(String, open: Bool, closed: Bool)] = [
        ("a", true, true), ("ă", false, true), ("â", false, true), ("e", true, true),
        ("ê", true, true), ("i", true, true), ("o", true, true), ("ô", true, true),
        ("ơ", true, true), ("u", true, true), ("ư", true, true), ("y", true, false),
        ("ai", true, false), ("ao", true, false), ("au", true, false), ("ay", true, false),
        ("âu", true, false), ("ây", true, false), ("eo", true, false), ("êu", true, false),
        ("ia", true, false), ("iê", false, true), ("iu", true, false), ("oa", true, true),
        ("oă", false, true), ("oe", true, true), ("oi", true, false), ("ôi", true, false),
        ("ơi", true, false), ("oo", false, true), ("ua", true, false), ("uâ", false, true),
        ("uê", true, true), ("ui", true, false), ("uô", false, true), ("uơ", true, false),
        ("ưa", true, false), ("ưi", true, false), ("ươ", false, true), ("ưu", true, false),
        ("uy", true, true), ("yê", false, true), ("iêu", true, false), ("oai", true, false),
        ("oao", true, false), ("oay", true, false), ("oeo", true, false), ("uây", true, false),
        ("uôi", true, false), ("ươi", true, false), ("ươu", true, false), ("uyê", false, true),
        ("uya", true, false), ("uyu", true, false), ("yêu", true, false),
    ]

    /// The letters of a nucleus written as Letter values, to compare marks.
    static let nucleusLetters: [(letters: [Letter], open: Bool, closed: Bool)] = nuclei.map {
        (Array($0.0).map(letterFor), $0.open, $0.closed)
    }

    static func letterFor(_ c: Character) -> Letter {
        switch c {
        case "â": return Letter(base: "a", upper: false, mark: .hat)
        case "ă": return Letter(base: "a", upper: false, mark: .breve)
        case "ê": return Letter(base: "e", upper: false, mark: .hat)
        case "ô": return Letter(base: "o", upper: false, mark: .hat)
        case "ơ": return Letter(base: "o", upper: false, mark: .horn)
        case "ư": return Letter(base: "u", upper: false, mark: .horn)
        default: return Letter(base: c, upper: false)
        }
    }

    /// Initial, vowel group and final of the letters; nil when vowels follow the final.
    static func split(_ l: [Letter]) -> Parts? {
        var i = 0
        while i < l.count, !l[i].isVowel { i += 1 }
        // "qu" and "gi" take their vowel into the initial when another vowel follows.
        if i == 1, l[0].base == "q", l.count > 1, l[1].base == "u", l[1].mark == .none {
            i = 2
        } else if i == 1, l[0].base == "g", l.count > 2, l[1].base == "i", l[1].mark == .none,
            l[2].isVowel
        {
            i = 2
        }
        var j = i
        while j < l.count, l[j].isVowel { j += 1 }
        for k in j..<l.count where l[k].isVowel { return nil }
        return Parts(initial: 0..<i, nucleus: i..<j, final: j..<l.count)
    }

    static func text(_ l: ArraySlice<Letter>) -> String { String(l.map(\.plain)) }

    /// Whether `ours` can still become `target`: same letters, and each mark either already
    /// right or not given yet.
    static func compatible(_ ours: ArraySlice<Letter>, _ target: [Letter], whole: Bool) -> Bool {
        if whole ? ours.count != target.count : ours.count > target.count { return false }
        for (a, b) in zip(ours, target) {
            if a.base != b.base { return false }
            if a.mark != .none && a.mark != b.mark { return false }
        }
        return true
    }

    /// Whether the letters (with this tone) are Vietnamese so far: a syllable or the start of one.
    static func plausible(_ l: [Letter], tone: Tone) -> Bool {
        guard let p = split(l) else { return false }
        let initial = text(l[p.initial])
        let final = text(l[p.final])
        if p.nucleus.isEmpty { return initialPrefixes.contains(initial) && tone == .none }
        guard initials.contains(initial) else { return false }
        // qu is followed by a, ă, â, e, ê, i, o, ơ or y, never by u or ư.
        if initial == "qu", let first = p.nucleus.first, l[first].base == "u" { return false }
        guard finals.contains(final) else { return false }
        let nucleus = l[p.nucleus]
        let fits = nucleusLetters.contains { n in
            p.final.isEmpty
                ? compatible(nucleus, n.letters, whole: false)
                : n.closed && compatible(nucleus, n.letters, whole: true)
        }
        guard fits else { return false }
        if stopFinals.contains(final), tone != .none, tone != .sac, tone != .nang { return false }
        // Spelling of the initial before front vowels.
        let first = nucleus.first!.base
        let front = first == "e" || first == "i" || first == "y"
        switch initial {
        case "k", "gh", "ngh": if !front { return false }
        case "c", "ng", "g": if front && !(initial == "g" && first == "i") { return false }
        default: break
        }
        return true
    }

    /// Whether the letters (with this tone) are a whole Vietnamese syllable, not only the start
    /// of one: every mark in place, and a vowel group that may end there ("tiê" is a start,
    /// "tiên" and "tia" are syllables).
    static func complete(_ l: [Letter], tone: Tone) -> Bool {
        guard plausible(l, tone: tone), let p = split(l), !p.nucleus.isEmpty else { return false }
        let nucleus = Array(l[p.nucleus]).map { Letter(base: $0.base, upper: false, mark: $0.mark) }
        let open = p.final.isEmpty
        return nucleusLetters.contains { n in
            (open ? n.open : n.closed) && n.letters.count == nucleus.count
                && zip(n.letters, nucleus).allSatisfy { $0.base == $1.base && $0.mark == $1.mark }
        }
    }

    /// Where the tone goes in the vowel group, as an index into the letters.
    static func toneIndex(_ l: [Letter], _ p: Parts, _ style: Orthography) -> Int? {
        let n = Array(p.nucleus)
        guard !n.isEmpty else { return nil }
        if let marked = n.last(where: { l[$0].mark != .none }) { return marked }
        if n.count == 1 { return n[0] }
        if !p.final.isEmpty { return n.last! }
        if n.count == 3 { return n[1] }
        let pair = String([l[n[0]].base, l[n[1]].base])
        if style == .modern, ["oa", "oe", "uy"].contains(pair) { return n[1] }
        return n[0]
    }

    /// The word as text: marks, the tone in its place, capitals as typed.
    static func render(_ l: [Letter], tone: Tone, style: Orthography) -> String {
        var letters = l
        // "ươ" with nothing after it is "uơ" (thuở, huơ).
        if let p = split(letters), p.final.isEmpty, p.nucleus.count == 2,
            text(letters[p.nucleus]) == "ươ", !letters[p.nucleus.upperBound - 1].autoHorn
        {
            letters[p.nucleus.lowerBound].mark = .none
        }
        let at = tone == .none ? nil : split(letters).flatMap { toneIndex(letters, $0, style) }
        var out = ""
        for (i, letter) in letters.enumerated() {
            var s = String(letter.plain)
            if i == at { s = (s + tone.combining).precomposedStringWithCanonicalMapping }
            out += letter.upper ? s.uppercased() : s
        }
        return out
    }
}
