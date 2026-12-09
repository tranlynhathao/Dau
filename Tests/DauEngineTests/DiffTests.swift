import XCTest

@testable import DauEngine

/// `DirectTyper.diff` reads bytes where it can. These tests hold it to the answer by definition
/// (`characterDiff`), and check what the byte path assumes about the text it accepts.
final class DiffTests: XCTestCase {
    /// The code points the byte path accepts.
    static let plain: [Unicode.Scalar] = ([0x20...0x7E, 0xA0...0x24F, 0x1E00...0x1EFF] as [ClosedRange<UInt32>])
        .flatMap { $0.compactMap(Unicode.Scalar.init) }

    func testEveryAcceptedCodePointIsACharacterOfItsOwn() {
        // No two of them join into one character, whatever the order.
        XCTAssertEqual(Self.plain.count, 95 + 432 + 256)
        var pairs = 0
        for a in Self.plain {
            for b in Self.plain {
                var s = String.UnicodeScalarView()
                s.append(a)
                s.append(b)
                pairs += 1
                if String(s).count != 2 { XCTFail("U+\(String(a.value, radix: 16)) joins U+\(String(b.value, radix: 16))") }
            }
        }
        XCTAssertEqual(pairs, 783 * 783)
        // The check does see a joined pair when there is one.
        XCTAssertEqual("e\u{301}".count, 1)
        XCTAssertEqual("\r\n".count, 1)
    }

    func testNoTwoAcceptedCodePointsAreTheSameCharacter() {
        // Unicode has characters with two code points (the Kelvin sign and K): none of them
        // may be in these ranges, or bytes that differ could be text that is the same.
        var seen: [String: Unicode.Scalar] = [:]
        for a in Self.plain {
            let form = String(a).decomposedStringWithCanonicalMapping
            if let other = seen[form] {
                XCTFail("U+\(String(a.value, radix: 16)) is U+\(String(other.value, radix: 16))")
            }
            seen[form] = a
        }
        XCTAssertEqual(seen.count, Self.plain.count)
    }

    func testBytePathGivesTheAnswerByDefinition() {
        var seed: UInt64 = 20_261_209
        func next(_ n: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % UInt64(n))
        }
        let letters = Array("aăâeêioôơuưyđdtnghcmáàảãạấầẩẫậắằẳẵặéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵĐÂƯ .-").map(String.init)
        // Text the byte path must refuse: marks on their own, one character in several code
        // points, a line end in two, an emoji sequence, a character with a second code point.
        let other = ["e\u{301}", "\u{302}", "\u{323}", "\r\n", "\n", "\t", "👨‍👩‍👧", "🇻🇳", "\u{212A}", "한", "\u{1100}\u{1161}", "中", "\u{D4E}", "\u{200D}", "\u{7F}"]
        func text(_ pool: [String], also: [String], _ length: Int) -> String {
            (0..<length).map { _ in next(10) == 0 && !also.isEmpty ? also[next(also.count)] : pool[next(pool.count)] }.joined()
        }
        var quick = 0
        for round in 0..<60_000 {
            let mixed = round % 3 == 2
            let also = mixed ? other : []
            let stem = text(letters, also: also, next(8))
            // Mostly two texts that start the same, as a word and its next state do.
            let old = stem + text(letters, also: also, next(4))
            let new = next(8) == 0 ? text(letters, also: also, next(9)) : stem + text(letters, also: also, next(4))
            let expected = DirectTyper.characterDiff(old, new)
            let got = DirectTyper.diff(old, new)
            XCTAssertEqual(got.0, expected.0, "\(old.debugDescription) → \(new.debugDescription)")
            XCTAssertEqual(Array(got.1.unicodeScalars), Array(expected.1.unicodeScalars), "\(old.debugDescription) → \(new.debugDescription)")
            if let direct = DirectTyper.quickDiff(old, new) {
                quick += 1
                XCTAssertEqual(direct.0, expected.0)
                XCTAssertEqual(Array(direct.1.unicodeScalars), Array(expected.1.unicodeScalars))
            } else {
                XCTAssertTrue(mixed, "refused plain text: \(old.debugDescription) → \(new.debugDescription)")
            }
        }
        // The byte path is the one that runs on Vietnamese text.
        XCTAssertGreaterThan(quick, 40_000)
    }

    func testOneCharacterInTwoSpellingsIsNotTypedAgain() {
        // "é" as e + ´ on screen, "én" wanted: the é is the same character, only "n" is typed.
        XCTAssertEqual(DirectTyper.diff("e\u{301}", "\u{E9}n").0, 0)
        XCTAssertEqual(DirectTyper.diff("e\u{301}", "\u{E9}n").1, "n")
        XCTAssertEqual(DirectTyper.diff("tiê", "tiế").0, 1)
        XCTAssertEqual(DirectTyper.diff("tiê", "tiế").1, "ế")
        XCTAssertEqual(DirectTyper.diff("tiếng", "tiếng").0, 0)
        XCTAssertEqual(DirectTyper.diff("tiếng", "").0, 5)
        XCTAssertEqual(DirectTyper.diff("", "việt").1, "việt")
    }
}
