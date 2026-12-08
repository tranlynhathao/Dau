import Foundation
import DauEngine

let usage = """
    dau vi | en | toggle         tiếng Việt / tiếng Anh cho app đang dùng
    dau hold | release           tiếng Anh tạm thời (Neovim normal mode), rồi trả lại
    dau reload                   đọc lại ~/.config/dau/english.txt
    dau log on | off             ghi nhật ký phím để tìm lỗi (off xoá nhật ký)
    dau status                   chế độ hiện tại (vi / en)
    dau type <phím Telex>        thử: dau type tieengs → tiếng
    dau sim <phím>               mô phỏng gõ vào ô chữ, < là backspace, | là click chuột
    """

let args = Array(CommandLine.arguments.dropFirst())
guard let verb = args.first else {
    print(usage)
    exit(0)
}

switch verb {
case "log":
    let name = args.dropFirst().first == "on" ? "log-on" : "log-off"
    DistributedNotificationCenter.default().postNotificationName(
        DauIDs.command, object: name, userInfo: nil, deliverImmediately: true)
    print(name == "log-on" ? "log: ~/Library/Logs/Dau/keys.log" : "log off, deleted")

case _ where Command(rawValue: verb) != nil:
    DistributedNotificationCenter.default().postNotificationName(
        DauIDs.command, object: verb, userInfo: nil, deliverImmediately: true)

case "status":
    let mode = UserDefaults(suiteName: DauIDs.bundle)?.string(forKey: "mode") ?? "unknown"
    print(mode)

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
