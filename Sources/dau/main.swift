import Foundation
import DauEngine

let usage = """
    dau vi | en | toggle         tiếng Việt / tiếng Anh cho app đang dùng
    dau hold | release           tiếng Anh tạm thời (Neovim normal mode), rồi trả lại
    dau reload                   đọc lại ~/.config/dau/english.txt
    dau status                   chế độ hiện tại (vi / en)
    dau type <phím Telex>        thử: dau type tieengs → tiếng
    dau sim <phím>               mô phỏng gõ vào ô chữ, < là backspace, | là click chuột
    dau bench [số vòng]          đo thời gian lõi Telex xử lý mỗi phím (chưa gồm gửi phím)
    """

let args = Array(CommandLine.arguments.dropFirst())
guard let verb = args.first else {
    print(usage)
    exit(0)
}

switch verb {
case "log":
    print("Bật hoặc tắt nhật ký phím trong menu của Dấu (V/E trên thanh menu). Nhật ký tự tắt sau 5 phút.")

case _ where Command(rawValue: verb) != nil:
    DistributedNotificationCenter.default().postNotificationName(
        DauIDs.command, object: verb, userInfo: nil, deliverImmediately: true)

case "status":
    let mode = UserDefaults(suiteName: DauIDs.bundle)?.string(forKey: "mode") ?? "unknown"
    print(mode)

case "bench":
    // Time per key press through the whole engine (Telex + what to retype), on real text.
    // `dau bench 5000` runs more rounds, for steadier numbers on a busy machine.
    let text = "Tooi muoons gox tieengs Vieejt thaatj nhanh vaf chinhs xacs, khoong bij nuoots chuwx hay nuoots daaus. Nguowif dduwowngf thuowr khuyur chuyeenj quyeets giwx gifn. git commit test data status "
    let keys: [Key] = text.map { $0 == " " ? .text(" ") : .text(String($0)) }
    let rounds = max(1, args.dropFirst().first.flatMap { Int($0) } ?? 200)
    var d = DirectTyper(composer: Composer(english: EnglishWords.load()))
    for k in keys { _ = d.handle(k) }  // warm up
    var samples: [UInt64] = []
    samples.reserveCapacity(rounds * keys.count)
    for _ in 0..<rounds {
        d.reset()
        for k in keys {
            let start = DispatchTime.now().uptimeNanoseconds
            _ = d.handle(k)
            samples.append(DispatchTime.now().uptimeNanoseconds - start)
        }
    }
    // The same keys again without a clock read around each: the mean time per key.
    let start = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<rounds {
        d.reset()
        for k in keys { _ = d.handle(k) }
    }
    let mean = Double(DispatchTime.now().uptimeNanoseconds - start) / Double(rounds * keys.count) / 1000
    samples.sort()
    func at(_ q: Double) -> Double { Double(samples[Int(q * Double(samples.count - 1))]) / 1000 }
    print(String(format: "%d key presses: mean %.2f µs, median %.1f µs, p99 %.1f µs, max %.1f µs", samples.count, mean, at(0.5), at(0.99), at(1)))

case "sim":
    var d = DirectTyper(composer: Composer(english: EnglishWords.load()))
    var buffer: [Character] = []
    for ch in args.dropFirst().joined(separator: " ") {
        if ch == "|" { d.reset(); continue }
        let key: Key = ch == "<" ? .backspace : .text(String(ch))
        func pass() {
            if ch == "<" { if !buffer.isEmpty { buffer.removeLast() } } else { buffer.append(ch) }
        }
        let edit = d.handle(key)
        switch edit {
        case .pass: pass()
        case .replace(let n, let s, let thenPass):
            buffer.removeLast(min(n, buffer.count))
            buffer += Array(s)
            if thenPass { pass() }
        }
        print("\(ch)  \(edit)  → \(String(buffer))")
    }

case "type":
    var c = Composer(english: EnglishWords.load())
    for ch in args.dropFirst().joined(separator: " ") {
        if ch == " " {
            print(c.committed, terminator: " ")
            c.reset()
        } else {
            c.type(ch)
        }
    }
    print(c.committed)

default:
    print(usage)
    exit(2)
}
