import Foundation
import XCTest

@testable import DauEngine

/// Real Vietnamese words written by hand, checked against Telex keys derived from the words
/// themselves (Unicode decomposition), not from Dấu's spelling tables. A mistake in those
/// tables cannot make these tests agree with it.
final class CorpusTests: XCTestCase {
    /// Old tone placement (the default): hòa, khỏe, thủy.
    static let words = """
        không người những được trong nhưng cũng đã với này các của là có một và cho đến khi thì
        như nhiều phải làm vào ra đi lên xuống biết việc năm ngày hôm nay thế nào gì đâu sao vậy
        rồi chưa đang sẽ mình tôi bạn anh chị em ông bà cô chú thầy trường học sinh viên giáo dục
        nghiên cứu khoa máy tính phần mềm mạng dữ liệu thuật toán chương trình ngôn ngữ tiếng Việt
        Nam Hà Nội Sài Gòn Huế Đà Nẵng nước đường phố xe nhà cửa sổ bàn ghế giường tủ quần áo
        giày dép ăn uống ngủ nghỉ chơi xem nghe nói đọc viết gõ chữ dấu hỏi ngã nặng sắc huyền
        quyển sách vở bút giấy khuya khuyết khuỷu Nguyễn quyết tuyệt chuyện truyện thuyền yêu yếu
        yên ước rượu hươu bướu cười mười lười tươi ngoài ngoái xoay xoáy khoai hoài ngoáy quạ quả
        quê quốc quý quỳ quăng quặng giữa giờ giỏi giếng gìn già gỡ ghi nghĩ nghĩa nghiêng kẻ kĩ
        hòa hóa hỏa họa khỏe xòe thủy tùy lũy hoàn toán khoảng hoặc thuyết huỳnh được trước thương
        phượng lượng mượn tiên biển kiếm miệng chiều muốn buồn cuối chuối luôn nuôi hưu lưu hiểu
        điều tiêu tưới tuổi muối khoái khuấy kìa mía chia mưa nữa múa chùa thuở ơn ơi ừ ạ ấy ở
        ĐƯỜNG VIỆT NAM Thương Đường Ước
        """.split(whereSeparator: \.isWhitespace).map(String.init)

    /// The same words where the two styles differ, in the new style: hoà, khoẻ, thuỷ.
    static let modern: [(old: String, new: String)] = [
        ("hòa", "hoà"), ("hóa", "hoá"), ("hỏa", "hoả"), ("họa", "hoạ"), ("khỏe", "khoẻ"),
        ("xòe", "xoè"), ("thủy", "thuỷ"), ("tùy", "tuỳ"), ("lũy", "luỹ"),
    ]

    /// Telex keys for a word, from its own letters: each base letter as typed, then the key for
    /// its mark (aa, aw, ow, uw, dd), and the tone key at the end of the word.
    static func telexKeys(_ word: String) -> String {
        var keys = ""
        var tone = ""
        for ch in word {
            if ch == "đ" { keys += "dd"; continue }
            if ch == "Đ" { keys += "Dd"; continue }
            let scalars = String(ch).decomposedStringWithCanonicalMapping.unicodeScalars
            guard let base = scalars.first else { continue }
            keys += String(base)
            for mark in scalars.dropFirst() {
                switch mark.value {
                case 0x0302: keys += String(base).lowercased()  // â ê ô
                case 0x0306, 0x031B: keys += "w"  // ă, ơ ư
                case 0x0301: tone = "s"
                case 0x0300: tone = "f"
                case 0x0309: tone = "r"
                case 0x0303: tone = "x"
                case 0x0323: tone = "j"
                default: XCTFail("unexpected mark U+\(String(mark.value, radix: 16)) in \(word)")
                }
            }
        }
        return keys + tone
    }

    func testEncoderIsIndependentOfTheEngine() {
        XCTAssertEqual(Self.telexKeys("tiếng"), "tieengs")
        XCTAssertEqual(Self.telexKeys("Đường"), "Dduwowngf")
        XCTAssertEqual(Self.telexKeys("ăn"), "awn")
    }

    func testCorpusOldStyle() {
        let telex = Telex(orthography: .old)
        for word in Self.words {
            let keys = Self.telexKeys(word)
            XCTAssertEqual(telex.compose(Array(keys)).text, word, "keys \(keys)")
        }
    }

    func testCorpusNewStyle() {
        let telex = Telex(orthography: .modern)
        for (old, new) in Self.modern {
            XCTAssertEqual(telex.compose(Array(Self.telexKeys(old))).text, new)
        }
    }

    /// Each word typed into a text field and ended with a space, as the app does it.
    func testCorpusTypedAndCommitted() {
        var typer = DirectTyper()
        var field = ""
        for word in Self.words {
            for k in Self.telexKeys(word) + " " {
                let key: Key = .text(String(k))
                switch typer.handle(key) {
                case .pass: field.append(k)
                case .replace(let delete, let insert, let thenPass):
                    field.removeLast(delete)
                    field += insert
                    if thenPass { field.append(k) }
                }
            }
        }
        XCTAssertEqual(field, Self.words.map { $0 + " " }.joined())
    }

    func testWholeSyllables() {
        let telex = Telex()
        for word in ["tiên", "tia", "hòa", "người", "quý", "gì", "khuya"] {
            XCTAssertTrue(telex.compose(Array(Self.telexKeys(word))).complete, word)
        }
        for start in ["tiê", "luô", "uyê", "gh"] {
            XCTAssertFalse(telex.compose(Array(Self.telexKeys(start))).complete, start)
        }
    }

    /// Words that are both English and Vietnamese follow the words around them.
    func testEnglishOrVietnameseByContext() {
        func type(_ text: String) -> String {
            var typer = DirectTyper(composer: Composer(english: EnglishWords()))
            var field = ""
            for k in text {
                switch typer.handle(.text(String(k))) {
                case .pass: field.append(k)
                case .replace(let delete, let insert, let thenPass):
                    field.removeLast(delete)
                    field += insert
                    if thenPass { field.append(k) }
                }
            }
            return field
        }
        XCTAssertEqual(type("this is a test "), "this is a test ")
        XCTAssertEqual(type("it has its own "), "it has its own ")
        XCTAssertEqual(type("has "), "há ")
        XCTAssertEqual(type("cos its nhaats "), "có ít nhất ")
        XCTAssertEqual(type("ddi of "), "đi ò ")
        XCTAssertEqual(type("camr own banj "), "cảm ơn bạn ")
        XCTAssertEqual(type("toi chajy test "), "toi chạy test ")
        XCTAssertEqual(type("hass "), "has ")
        XCTAssertEqual(type("pass data yes "), "pass data yes ")
    }

    func testLongWordsAreTypedAsIs() {
        var composer = Composer()
        let long = "averyveryverylongidentifiers"
        for k in long { composer.type(k) }
        XCTAssertEqual(composer.text, long)
        XCTAssertLessThanOrEqual(composer.keys.count, long.count)
    }
}
