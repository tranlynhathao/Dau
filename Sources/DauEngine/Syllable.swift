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
enum Mark: UInt8, Equatable, Sendable {
    case none
    case hat    // â ê ô
    case breve  // ă
    case horn   // ơ ư
}

/// One letter of the word being typed. It is a few bytes and nothing else, so the letters of a
/// word are copied and compared without touching a string.
struct Letter: Equatable, Sendable {
    /// The letter a…z, lowercase, as its ASCII byte. `Plain.dStroke` for the character đ
    /// arriving as a letter of its own (not typed "dd"). 0 for any other character: its text
    /// is kept beside the letters (`Telex.State.others`), since nothing but writing it out
    /// ever needs it.
    var code: UInt8
    var upper: Bool
    var mark: Mark = .none
    var stroke = false  // đ
    /// An ư typed as a lone "w": pressed again it gives back "w".
    var fromW = false
    /// An ơ added because it follows ư ("thw" + "ong" is "thương"): kept as ươ even with
    /// nothing after it yet, since the word is still being typed.
    var autoHorn = false

    init(
        code: UInt8, upper: Bool, mark: Mark = .none, stroke: Bool = false, fromW: Bool = false,
        autoHorn: Bool = false
    ) {
        self.code = code
        self.upper = upper
        self.mark = mark
        self.stroke = stroke
        self.fromW = fromW
        self.autoHorn = autoHorn
    }

    /// From a character, for tables and tests.
    init(base: Character, upper: Bool, mark: Mark = .none, stroke: Bool = false) {
        let v = base.asciiValue ?? 0
        let code = base == "đ" ? Plain.dStroke : v >= Self.a && v <= Self.z ? v : 0
        self.init(code: code, upper: upper, mark: mark, stroke: stroke)
    }

    static let a = UInt8(ascii: "a")
    static let d = UInt8(ascii: "d")
    static let e = UInt8(ascii: "e")
    static let g = UInt8(ascii: "g")
    static let i = UInt8(ascii: "i")
    static let o = UInt8(ascii: "o")
    static let q = UInt8(ascii: "q")
    static let u = UInt8(ascii: "u")
    static let w = UInt8(ascii: "w")
    static let y = UInt8(ascii: "y")
    static let z = UInt8(ascii: "z")

    /// The lowercase letter.
    var base: Character { code == Plain.dStroke ? "đ" : Character(UnicodeScalar(code)) }

    /// A key a…z: the only letters Telex works on.
    var isKey: Bool { code >= Self.a && code <= Self.z }

    var isVowel: Bool {
        code == Self.a || code == Self.e || code == Self.i || code == Self.o || code == Self.u || code == Self.y
    }

    /// The lowercase letter without its tone, as one byte: a…z as they are, the letters of
    /// their own below, `Plain.other` for a character that is not a letter a…z.
    var plain: UInt8 {
        switch (code, mark) {
        case (Self.a, .hat): return Plain.aHat
        case (Self.a, .breve): return Plain.aBreve
        case (Self.e, .hat): return Plain.eHat
        case (Self.o, .hat): return Plain.oHat
        case (Self.o, .horn): return Plain.oHorn
        case (Self.u, .horn): return Plain.uHorn
        case (Self.d, _) where stroke: return Plain.dStroke
        case (0, _): return Plain.other
        default: return code
        }
    }
}

/// The bytes that stand for the Vietnamese letters outside a…z, and the text of each byte.
enum Plain {
    static let aHat: UInt8 = 0x80  // â
    static let aBreve: UInt8 = 0x81  // ă
    static let eHat: UInt8 = 0x82  // ê
    static let oHat: UInt8 = 0x83  // ô
    static let oHorn: UInt8 = 0x84  // ơ
    static let uHorn: UInt8 = 0x85  // ư
    static let dStroke: UInt8 = 0x86  // đ
    static let other: UInt8 = 0xFF
    static let extra: [Character] = ["â", "ă", "ê", "ô", "ơ", "ư", "đ"]

    static func character(_ plain: UInt8) -> Character {
        plain >= aHat && plain <= dStroke ? extra[Int(plain - aHat)] : Character(UnicodeScalar(plain))
    }

    static func byte(_ c: Character) -> UInt8 {
        if let i = extra.firstIndex(of: c) { return aHat + UInt8(i) }
        if let v = c.asciiValue, v >= Letter.a, v <= Letter.z { return v }
        return other
    }

    /// Up to four letters as one number, so a cluster is looked up without making a string.
    /// Anything longer is `UInt32.max`, which no table holds.
    static func pack(_ s: String) -> UInt32 {
        guard s.count <= 4 else { return .max }
        var v: UInt32 = 0
        for (i, c) in s.enumerated() { v |= UInt32(byte(c)) << UInt32(8 * i) }
        return v
    }

    static func pack(_ l: [Letter], _ r: Range<Int>) -> UInt32 {
        guard r.count <= 4 else { return .max }
        var v: UInt32 = 0
        var shift: UInt32 = 0
        for i in r {
            v |= UInt32(l[i].plain) << shift
            shift += 8
        }
        return v
    }

    /// Index of a plain letter in `Spelling.glyphs`.
    static func index(_ plain: UInt8) -> Int {
        plain >= aHat ? 26 + Int(plain - aHat) : Int(plain - Letter.a)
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

    // The same tables as numbers (`Plain.pack`): a short list is searched faster than a
    // string is hashed.
    static let initialCodes = ContiguousArray(initials.map(Plain.pack))
    static let initialPrefixCodes = ContiguousArray(initialPrefixes.map(Plain.pack))
    static let finalCodes = ContiguousArray(finals.map(Plain.pack))
    static let stopFinalCodes = ContiguousArray(stopFinals.map(Plain.pack))
    private static let qu = Plain.pack("qu")
    private static let gi = Plain.pack("gi")
    private static let k = Plain.pack("k")
    private static let gh = Plain.pack("gh")
    private static let ngh = Plain.pack("ngh")
    private static let c = Plain.pack("c")
    private static let ng = Plain.pack("ng")
    private static let g = Plain.pack("g")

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

    /// A vowel group as two numbers: its letters a…z, and the mark on each, a byte apiece.
    struct Nucleus {
        var bases: UInt32
        var marks: UInt32
        var count: Int
        var open: Bool
        var closed: Bool
    }

    static let nucleusTable: ContiguousArray<Nucleus> = ContiguousArray(
        nuclei.map { n in
            let letters = Array(n.0).map(letterFor)
            let (bases, marks) = packVowels(letters, 0..<letters.count)
            return Nucleus(bases: bases, marks: marks, count: letters.count, open: n.open, closed: n.closed)
        })

    /// The vowels in `r` as `Nucleus` holds them. No vowel group is longer than three letters.
    static func packVowels(_ l: [Letter], _ r: Range<Int>) -> (bases: UInt32, marks: UInt32) {
        var bases: UInt32 = 0
        var marks: UInt32 = 0
        var shift: UInt32 = 0
        for i in r {
            bases |= UInt32(l[i].code) << shift
            marks |= UInt32(l[i].mark.rawValue) << shift
            shift += 8
        }
        return (bases, marks)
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
        let count = l.count
        var i = 0
        while i < count, !l[i].isVowel { i += 1 }
        // "qu" and "gi" take their vowel into the initial when another vowel follows.
        if i == 1, l[0].code == Letter.q, count > 1, l[1].code == Letter.u, l[1].mark == .none {
            i = 2
        } else if i == 1, l[0].code == Letter.g, count > 2, l[1].code == Letter.i, l[1].mark == .none,
            l[2].isVowel
        {
            i = 2
        }
        var j = i
        while j < count, l[j].isVowel { j += 1 }
        var k = j
        while k < count {
            if l[k].isVowel { return nil }
            k += 1
        }
        return Parts(initial: 0..<i, nucleus: i..<j, final: j..<count)
    }

    /// The letters as text, without tone or capitals (for tables and tests; the engine itself
    /// compares packed numbers).
    static func text(_ l: ArraySlice<Letter>) -> String { String(l.map { Plain.character($0.plain) }) }

    /// Whether the vowels in `r` can still become a vowel group: the same letters, and each
    /// mark either already right or not given yet. With a final after them the group must be
    /// whole and one that takes a final; with none, any group they begin will do.
    private static func nucleusFits(_ l: [Letter], _ r: Range<Int>, closed: Bool) -> Bool {
        let count = r.count
        guard count <= 3 else { return false }
        let (bases, marks) = packVowels(l, r)
        let mask: UInt32 = count == 3 ? 0xFF_FFFF : count == 2 ? 0xFFFF : 0xFF
        for n in nucleusTable {
            if closed {
                guard n.closed, n.bases == bases else { continue }
            } else {
                guard n.count >= count, n.bases & mask == bases else { continue }
            }
            // A mark that is given must be the group's; one not given yet may still come.
            var fits = true
            var shift: UInt32 = 0
            for _ in 0..<count {
                let ours = (marks >> shift) & 0xFF
                if ours != 0, ours != (n.marks >> shift) & 0xFF {
                    fits = false
                    break
                }
                shift += 8
            }
            if fits { return true }
        }
        return false
    }

    /// Whether the letters (with this tone) are Vietnamese so far: a syllable or the start of one.
    static func plausible(_ l: [Letter], tone: Tone) -> Bool {
        guard let p = split(l) else { return false }
        let initial = Plain.pack(l, p.initial)
        if p.nucleus.isEmpty { return initialPrefixCodes.contains(initial) && tone == .none }
        guard initialCodes.contains(initial) else { return false }
        let first = l[p.nucleus.lowerBound].code
        // qu is followed by a, ă, â, e, ê, i, o, ơ or y, never by u or ư.
        if initial == qu, first == Letter.u { return false }
        let final = Plain.pack(l, p.final)
        guard finalCodes.contains(final) else { return false }
        guard nucleusFits(l, p.nucleus, closed: !p.final.isEmpty) else { return false }
        if tone != .none, tone != .sac, tone != .nang, stopFinalCodes.contains(final) { return false }
        // Spelling of the initial before front vowels.
        let front = first == Letter.e || first == Letter.i || first == Letter.y
        if initial == k || initial == gh || initial == ngh {
            if !front { return false }
        } else if initial == c || initial == ng || initial == g {
            if front && !(initial == g && first == Letter.i) { return false }
        }
        return true
    }

    /// Whether the letters (with this tone) are a whole Vietnamese syllable, not only the start
    /// of one: every mark in place, and a vowel group that may end there ("tiê" is a start,
    /// "tiên" and "tia" are syllables).
    ///
    /// A syllable closed by c, ch, p or t carries sắc or nặng and nothing else: without a tone
    /// it is still being typed ("viêt" before its j), or it is not Vietnamese ("deep", "root").
    static func complete(_ l: [Letter], tone: Tone) -> Bool {
        guard plausible(l, tone: tone), let p = split(l), !p.nucleus.isEmpty else { return false }
        if tone == .none, stopFinalCodes.contains(Plain.pack(l, p.final)) { return false }
        return whole(l, p)
    }

    /// The letters are a whole syllable but for the tone that c, ch, p or t at the end calls
    /// for, and every mark on them came from a doubled vowel ("dêp" from "deep", "dât" from
    /// "data"): the keys may as well spell a foreign word. Marks made with w or dd ("rưc",
    /// "đat") are Telex and nothing else, so those are a Vietnamese word short of its tone.
    static func looksForeign(_ l: [Letter], tone: Tone) -> Bool {
        guard tone == .none, plausible(l, tone: tone), let p = split(l), !p.nucleus.isEmpty else { return false }
        guard stopFinalCodes.contains(Plain.pack(l, p.final)), whole(l, p) else { return false }
        return !l.contains { $0.stroke || $0.mark == .horn || $0.mark == .breve }
    }

    /// Every mark in place, and a vowel group that may end where it does.
    private static func whole(_ l: [Letter], _ p: Parts) -> Bool {
        guard p.nucleus.count <= 3 else { return false }
        let (bases, marks) = packVowels(l, p.nucleus)
        let open = p.final.isEmpty
        return nucleusTable.contains { n in
            (open ? n.open : n.closed) && n.bases == bases && n.marks == marks
        }
    }

    /// Where the tone goes in the vowel group, as an index into the letters.
    static func toneIndex(_ l: [Letter], _ p: Parts, _ style: Orthography) -> Int? {
        let n = p.nucleus
        guard !n.isEmpty else { return nil }
        if let marked = n.last(where: { l[$0].mark != .none }) { return marked }
        if n.count == 1 { return n.lowerBound }
        if !p.final.isEmpty { return n.upperBound - 1 }
        if n.count == 3 { return n.lowerBound + 1 }
        let first = l[n.lowerBound].code
        let second = l[n.lowerBound + 1].code
        if style == .modern,
            (first == Letter.o && (second == Letter.a || second == Letter.e))
                || (first == Letter.u && second == Letter.y)
        {
            return n.lowerBound + 1
        }
        return n.lowerBound
    }

    /// Every letter as it is written, by plain letter, tone and case: worked out once, with
    /// Unicode's own composition and case rules, so writing a word is a look-up per letter.
    static let glyphs: [String] = {
        var out: [String] = []
        let plains = (Letter.a...Letter.z).map { Plain.character($0) } + Plain.extra
        for p in plains {
            for tone in Tone.allCases {
                var s = String(p)
                if tone != .none { s = (s + tone.combining).precomposedStringWithCanonicalMapping }
                out.append(s)
                out.append(s.uppercased())
            }
        }
        return out
    }()

    /// The word as text: marks, the tone in its place, capitals as typed. `others` is the text
    /// of the letters that are not a…z, in order.
    static func render(_ l: [Letter], others: [String] = [], tone: Tone, style: Orthography) -> String {
        var letters = l
        var p = split(l)
        // "ươ" with nothing after it is "uơ" (thuở, huơ).
        if let parts = p, parts.final.isEmpty, parts.nucleus.count == 2 {
            let first = parts.nucleus.lowerBound
            if l[first].plain == Plain.uHorn, l[first + 1].plain == Plain.oHorn, !l[first + 1].autoHorn {
                letters[first].mark = .none
                // Without its horn the u may belong to the initial ("quơ").
                p = split(letters)
            }
        }
        let at = tone == .none ? nil : p.flatMap { toneIndex(letters, $0, style) }
        var out = ""
        var other = 0
        for (i, letter) in letters.enumerated() {
            if letter.code == 0 {
                if other < others.count { out += others[other] }
                other += 1
                continue
            }
            let glyph = (Plain.index(letter.plain) * Tone.allCases.count + (i == at ? tone.rawValue : 0)) * 2
            out += glyphs[glyph + (letter.upper ? 1 : 0)]
        }
        return out
    }
}
