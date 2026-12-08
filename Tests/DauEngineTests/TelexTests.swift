import XCTest

@testable import DauEngine

final class TelexTests: XCTestCase {
    let old = Telex(orthography: .old)
    let modern = Telex(orthography: .modern)

    func t(_ keys: String, _ style: Orthography = .old) -> String {
        (style == .old ? old : modern).compose(Array(keys)).text
    }

    func testWords() {
        let cases: [(String, String)] = [
            ("vieetj", "việt"), ("tieengs", "tiếng"), ("nguowif", "người"), ("dduwowngf", "đường"),
            ("hoaf", "hòa"), ("thuyr", "thủy"), ("khoer", "khỏe"), ("quar", "quả"), ("gias", "giá"),
            ("gif", "gì"), ("giuwowngf", "giường"), ("thuowr", "thuở"), ("nghieeng", "nghiêng"),
            ("toans", "toán"), ("hoanf", "hoàn"), ("khuyur", "khuỷu"), ("ngoaif", "ngoài"),
            ("chuyeenj", "chuyện"), ("quyeets", "quyết"), ("muaf", "mùa"), ("muwa", "mưa"),
            ("cuwus", "cứu"), ("guwir", "gửi"), ("dduwngs", "đứng"), ("xoawns", "xoắn"),
            ("khuaays", "khuấy"), ("yeeu", "yêu"), ("ddi", "đi"), ("ddaaux", "đẫu"), ("mootj", "một"),
            ("hai", "hai"), ("bas", "bá"), ("baf", "bà"), ("bar", "bả"), ("bax", "bã"), ("baj", "bạ"),
            ("w", "ư"), ("wf", "ừ"), ("nhw", "như"), ("tuw", "tư"), ("huow", "huơ"),
            ("ngoao", "ngoao"), ("ngoeor", "ngoẻo"), ("xooong", "xoong"), ("quaanf", "quần"), ("giowf", "giờ"), ("gioongs", "giống"), ("ddeemf", "đềm"),
        ]
        for (keys, want) in cases { XCTAssertEqual(t(keys), want, keys) }
    }

    func testUHornThenOIsUOHorn() {
        for (keys, want) in [("thwong", "thương"), ("twoi", "tươi"), ("hwou", "hươu"), ("nguwoi", "người".replacingOccurrences(of: "ờ", with: "ơ")),
            ("khwong", "khương"), ("thwo", "thươ"), ("nwowc", "nươc"), ("thwongf", "thường"), ("dduwongf", "đường"), ("giwx", "giữ"), ("giwongf", "giường")]
        {
            XCTAssertEqual(t(keys), want, keys)
        }
    }

    /// Every valid syllable, typed the ways people really type it: tone at the end or right
    /// after the vowels, marks right after their letter or at the end of the word, ư as "w"
    /// or "uw", ươ as "uow", "wow" or "wo". Each way must give the syllable.
    func testEveryCommonKeyOrder() {
        var checked = 0
        var failures: [String] = []
        for style in [Orthography.old, .modern] {
            let telex = Telex(orthography: style)
            for (word, ways) in Self.syllablesWithKeyOrders(style) {
                for keys in ways {
                    checked += 1
                    let got = telex.compose(Array(keys)).text
                    if got != word, failures.count < 40 { failures.append("\(keys) → \(got), want \(word)") }
                }
            }
        }
        XCTAssert(failures.isEmpty, "\n" + failures.joined(separator: "\n"))
        XCTAssertGreaterThan(checked, 50000)
    }

    static func syllablesWithKeyOrders(_ style: Orthography) -> [(String, Set<String>)] {
        let toneKey: [Tone: String] = [.none: "", .sac: "s", .huyen: "f", .hoi: "r", .nga: "x", .nang: "j"]
        var out: [(String, Set<String>)] = []
        for i in Spelling.initials.sorted() {
            for n in Spelling.nuclei where n.0 != "oo" {
                let finals = (n.open ? [""] : []) + (n.closed ? ["c", "ch", "m", "n", "ng", "nh", "p", "t"] : [])
                for f in finals {
                    for tone in Tone.allCases {
                        let letters = Array(i + n.0 + f).map(Spelling.letterFor)
                        guard let p = Spelling.split(letters), Spelling.text(letters[p.initial]) == i,
                            Spelling.plausible(letters, tone: tone)
                        else { continue }
                        let word = Spelling.render(letters, tone: tone, style: style)
                        // Ways to type the initial, the vowels (marks now or deferred), the tone.
                        let ini = i.replacingOccurrences(of: "đ", with: "dd")
                        var vowelWays: [(String, String)] = []  // (typed in place, typed at the end)
                        let plainVowels = String(n.0.map { c -> Character in
                            switch c { case "â", "ă": return "a"; case "ê": return "e"; case "ô", "ơ": return "o"; case "ư": return "u"; default: return c }
                        })
                        let marked = n.0.map { c -> String in
                            switch c {
                            case "â": return "aa"; case "ă": return "aw"; case "ê": return "ee"; case "ô": return "oo"
                            case "ơ": return "ow"; case "ư": return "uw"; default: return String(c)
                            }
                        }.joined()
                        vowelWays.append((marked, ""))
                        if n.0.contains("ươ") {
                            vowelWays.append((n.0.replacingOccurrences(of: "ươ", with: "uow"), ""))
                            vowelWays.append((n.0.replacingOccurrences(of: "ươ", with: "wo"), ""))
                        }
                        // Deferred mark: the plain vowels now, the mark key at the end.
                        if n.0.contains(where: { "âêô".contains($0) }), let c = n.0.first(where: { "âêô".contains($0) }) {
                            let key = c == "â" ? "a" : c == "ê" ? "e" : "o"
                            vowelWays.append((plainVowels, key))
                        } else if n.0.contains(where: { "ăơư".contains($0) }) {
                            vowelWays.append((plainVowels, "w"))
                        }
                        var ways: Set<String> = []
                        let tk = toneKey[tone]!
                        for (v, end) in vowelWays {
                            ways.insert(ini + v + f + end + tk)
                            ways.insert(ini + v + f + tk + end)
                            if !f.isEmpty { ways.insert(ini + v + tk + f + end) }
                        }
                        // ư at the very start of the vowels typed as a lone "w" (thw…, nhw…).
                        if n.0.hasPrefix("ư"), !i.isEmpty, i != "qu" {
                            let rest = String(n.0.dropFirst())
                            let restKeys = rest == "ơ" ? "o" : rest.replacingOccurrences(of: "ơ", with: "o")
                            ways.insert(ini + "w" + restKeys + f + tk)
                        }
                        out.append((word, ways))
                    }
                }
            }
        }
        return out
    }

    func testFreeOrder() {
        XCTAssertEqual(t("tasn"), "tán")
        XCTAssertEqual(t("toasn"), "toán")
        XCTAssertEqual(t("trana"), "trân")
        XCTAssertEqual(t("vieejt"), "việt")
        XCTAssertEqual(t("nguoiwf"), "người")
        XCTAssertEqual(t("dduongwf"), "đường")
        XCTAssertEqual(t("didf"), "đì")
    }

    func testToneChangesAndRemoval() {
        XCTAssertEqual(t("basf"), "bà")
        XCTAssertEqual(t("basz"), "ba")
        XCTAssertEqual(t("z"), "z")
    }

    func testModernPlacement() {
        XCTAssertEqual(t("hoaf", .modern), "hoà")
        XCTAssertEqual(t("thuyr", .modern), "thuỷ")
        XCTAssertEqual(t("khoer", .modern), "khoẻ")
        XCTAssertEqual(t("muaf", .modern), "mùa")
        XCTAssertEqual(t("hoanf", .modern), "hoàn")
    }

    func testCancelWithTheSameKey() {
        XCTAssertEqual(t("ass"), "as")
        XCTAssertEqual(t("aaa"), "aa")
        XCTAssertEqual(t("ww"), "w")
        XCTAssertEqual(t("ddd"), "dd")
        XCTAssertEqual(t("aww"), "aw")
        XCTAssertEqual(old.compose(Array("ass")).escaped, true)
    }

    func testCapitals() {
        XCTAssertEqual(t("VIEETJ"), "VIỆT")
        XCTAssertEqual(t("Dduwowngf"), "Đường")
        XCTAssertEqual(t("NGUWOWIF"), "NGƯỜI")
        XCTAssertEqual(t("W"), "Ư")
    }

    func testNotVietnameseStaysAsTyped() {
        for w in ["status", "commit", "nvim", "git", "push", "pull", "merge", "npm", "mkdir", "ls",
            "cd", "rm", "sudo", "make", "hello", "please", "class", "string", "tmux", "brew",
            "python", "swift", "claude", "codex", "ssh", "http", "fork", "draft"]
        {
            XCTAssertEqual(t(w), w, w)
        }
    }

    func testEveryValidSyllableTypesBack() {
        let initials = Spelling.initials.sorted()
        var checked = 0
        for style in [Orthography.old, .modern] {
            let telex = Telex(orthography: style)
            for i in initials {
                // "oo" (xoong) is typed "ooo" in Telex: two o keys make ô.
                for n in Spelling.nuclei where n.0 != "oo" {
                    let finals = (n.open ? [""] : []) + (n.closed ? ["c", "ch", "m", "n", "ng", "nh", "p", "t"] : [])
                    for f in finals {
                        for tone in Tone.allCases {
                            let letters = Array(i + n.0 + f).map(Spelling.letterFor).map { l -> Letter in
                                var l = l
                                if l.base == "đ" { l = Letter(base: "d", upper: false, stroke: true) }
                                return l
                            }
                            guard let p = Spelling.split(letters),
                                Spelling.text(letters[p.initial]) == i,
                                Spelling.plausible(letters, tone: tone)
                            else { continue }
                            let word = Spelling.render(letters, tone: tone, style: style)
                            let back = telex.compose(Composer.keys(for: word)).text
                            XCTAssertEqual(back, word, "\(word) ← \(String(Composer.keys(for: word)))")
                            checked += 1
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(checked, 10000)
    }
}

final class ComposerTests: XCTestCase {
    func typed(_ s: String) -> Composer {
        var c = Composer()
        for ch in s { c.type(ch) }
        return c
    }

    func testEnglishWordsAreWrittenAsTyped() {
        XCTAssertEqual(typed("test").text, "tét")
        XCTAssertEqual(typed("test").committed, "test")
        XCTAssertEqual(typed("pass").text, "pas")
        XCTAssertEqual(typed("pass").committed, "pass")
        XCTAssertEqual(typed("data").committed, "data")
        XCTAssertEqual(typed("tets").committed, "tét")
        XCTAssertEqual(typed("issue").committed, "issue")
        XCTAssertEqual(typed("yes").committed, "yes")
        XCTAssertEqual(typed("class").committed, "class")
    }

    func testBackspaceTakesOffTheLastLetterShown() {
        var c = typed("tieengs")
        XCTAssertEqual(c.text, "tiếng")
        c.backspace()
        XCTAssertEqual(c.text, "tiến")
        c.type("g")
        XCTAssertEqual(c.text, "tiếng")
        c = typed("nguowif")
        c.backspace()
        XCTAssertEqual(c.text, "ngườ")
        c.backspace()
        XCTAssertEqual(c.text, "ngư")
        c = typed("pass")
        c.backspace()
        XCTAssertEqual(c.text, "pa")
        c = typed("status")
        c.backspace()
        XCTAssertEqual(c.text, "statu")
        c = typed("a")
        c.backspace()
        XCTAssertTrue(c.isEmpty)
        c.type("a")
        c.type("s")
        XCTAssertEqual(c.text, "á")
    }

    func testKeysForText() {
        XCTAssertEqual(String(Composer.keys(for: "tiếng")), "tieengs")
        XCTAssertEqual(String(Composer.keys(for: "Đường")), "DDuwowngf")
        XCTAssertEqual(String(Composer.keys(for: "thuở")), "thuowr")
    }
}

final class DirectTyperTests: XCTestCase {
    func run(_ keys: [Key], _ d: inout DirectTyper) -> [Edit] { keys.map { d.handle($0) } }
    func letters(_ s: String) -> [Key] { s.map { .text(String($0)) } }

    /// Applies edits to a text buffer the way an application would see them.
    func typeInto(_ keys: [Key]) -> String {
        var d = DirectTyper()
        var buffer: [Character] = []
        for k in keys {
            func pass() {
                switch k {
                case .text(let s): buffer += Array(s)
                case .backspace: if !buffer.isEmpty { buffer.removeLast() }
                default: break
                }
            }
            switch d.handle(k) {
            case .pass: pass()
            case .replace(let n, let s, let thenPass):
                buffer.removeLast(n)
                buffer += Array(s)
                if thenPass { pass() }
            }
        }
        return String(buffer)
    }

    func testPlainLettersPassThrough() {
        var d = DirectTyper()
        XCTAssertEqual(run(letters("git"), &d), [.pass, .pass, .pass])
        XCTAssertEqual(d.handle(.text(" ")), .pass)
    }

    func testOnlyTheChangedPartIsRetyped() {
        var d = DirectTyper()
        XCTAssertEqual(run(letters("tieng"), &d), Array(repeating: .pass, count: 5))
        XCTAssertEqual(d.handle(.text("s")), .replace(delete: 3, insert: "éng", thenPass: false))
        XCTAssertEqual(d.handle(.text("e")), .replace(delete: 3, insert: "ếng", thenPass: false))
    }

    func testSentences() {
        XCTAssertEqual(typeInto(letters("Tooi muoons gox tieengs Vieejt.")), "Tôi muốn gõ tiếng Việt.")
        XCTAssertEqual(typeInto(letters("git commit test data") + [.other]), "git commit test data")
        XCTAssertEqual(typeInto(letters("test") + [.other]), "test")
        XCTAssertEqual(typeInto(letters("nguowif") + [.backspace, .backspace] + letters("i")), "ngưi")
        XCTAssertEqual(typeInto(letters("ab") + [.backspace, .backspace, .backspace]), "")
        XCTAssertEqual(typeInto(letters("hello") + [.shortcut] + letters("as")), "helloá")
    }

    func testBackspaceIntoAWordPicksItUpAgain() {
        XCTAssertEqual(typeInto(letters("a ") + [.backspace] + letters("s")), "á")
        XCTAssertEqual(typeInto(letters("tieeng toi") + Array(repeating: .backspace, count: 4) + letters("s toi")), "tiếng toi")
        XCTAssertEqual(typeInto(letters("nguoi ") + [.backspace] + letters("wf")), "người")
        XCTAssertEqual(typeInto(letters("test ") + [.backspace] + letters("s")), "tests")
        XCTAssertEqual(typeInto(letters("a, ") + [.backspace, .backspace] + letters("s")), "á")
        // After Return or an arrow nothing is known about the text before the cursor.
        XCTAssertEqual(typeInto(letters("a") + [.other, .backspace] + letters("s")), "s")
    }

    /// Random typing, with backspaces, spaces and punctuation: what the application ends up
    /// with must always be what the typer believes it has, or the next fix deletes the wrong
    /// characters (the "swallowed letters" kind of bug).
    func testRandomTypingStaysInStep() {
        var seed: UInt64 = 0x5EED
        func next(_ n: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 33) % UInt64(n))
        }
        let alphabet = Array("aaeeiioouuyddwwsfrxjzngthcqkmlpbv AEDWS,.")
        for run in 0..<4000 {
            var d = DirectTyper()
            var buffer: [Character] = []
            var trail = ""
            for _ in 0..<(1 + next(40)) {
                let roll = next(100)
                let key: Key = roll < 15 ? .backspace : roll < 18 ? .other : .text(String(alphabet[next(alphabet.count)]))
                trail += key == .backspace ? "<" : key == .other ? "⏎" : { if case .text(let s) = key { return s } else { return "" } }()
                switch d.handle(key) {
                case .pass:
                    apply(key, &buffer)
                case .replace(let n, let s, let thenPass):
                    XCTAssertLessThanOrEqual(n, buffer.count, "run \(run): \(trail)")
                    buffer.removeLast(min(n, buffer.count))
                    buffer += Array(s)
                    if thenPass { apply(key, &buffer) }
                }
                if key == .other { buffer = [] }
                XCTAssertEqual(String(buffer), d.line, "run \(run): \(trail)")
                if String(buffer) != d.line { return }
            }
        }
    }

    private func apply(_ key: Key, _ buffer: inout [Character]) {
        switch key {
        case .text(let s): buffer += Array(s)
        case .backspace: if !buffer.isEmpty { buffer.removeLast() }
        default: break
        }
    }

    func testAMistakeDoesNotStopMarksForTheWord() {
        XCTAssertEqual(typeInto(letters("ass") + [.backspace] + letters("s")), "á")
        XCTAssertEqual(typeInto(letters("tienq") + [.backspace] + letters("gs")), "tiéng")
        XCTAssertEqual(typeInto(letters("vieejtt") + [.backspace]), "việt")
        XCTAssertEqual(typeInto(letters("vieett") + [.backspace] + letters("j")), "việt")
        XCTAssertEqual(typeInto(letters("hieenjk") + [.backspace] + letters("f")), "hiền")
        XCTAssertEqual(typeInto(letters("thuongww") + [.backspace] + letters("wf")), "thường")
        XCTAssertEqual(typeInto(letters("cass ") + [.backspace, .backspace] + letters("f")), "cà")
    }

    func testEnglishModePassesEverything() {
        var d = DirectTyper(vietnamese: false)
        XCTAssertEqual(run(letters("as") + [.backspace], &d), [.pass, .pass, .pass])
    }
}
