import Foundation

/// English words that Telex would turn into Vietnamese-looking text ("test" → "tét"): when one of
/// them is typed, the word is written as typed. Most English words never need this, since a word
/// that cannot be Vietnamese stays as typed anyway ("commit", "status", "nvim").
///
/// Words whose Telex form is common Vietnamese are left out on purpose: "six" (sĩ), "max" (mã),
/// "mix" (mĩ), "set" (sét), "box" (bõ), "as" (á), "its" (ít). Add your own in
/// ~/.config/dau/english.txt, one word per line.
public struct EnglishWords: Sendable {
    public static let builtIn: Set<String> = [
        "is", "if", "of", "or", "us", "yes", "has", "was", "his", "hers", "does", "goes", "uses",
        "test", "tests", "data", "dir", "dirs", "args", "vars", "res", "ref", "refs", "docs",
        "todos", "repos", "logs", "jobs", "tabs", "ops", "devs", "devops", "aws", "gcs", "nix",
        "fix", "fixes", "tex", "latex", "bibtex", "regex", "index", "unix", "linux", "redis",
        "issue", "issues", "pass", "less", "loss", "boss", "toss", "mass", "miss", "kiss", "mess",
        "class", "cross", "press", "process", "access", "success", "address",
        "bash", "zsh", "rust", "just", "must", "most", "post", "host", "ghost", "cost", "lost",
        "list", "last", "past", "fast", "first", "best", "rest", "nest", "west", "jest", "vitest",
        "json", "jsx", "tsx", "css", "sass", "less", "dist", "assets", "js", "ts", "rs", "cs",
        "after", "over", "user", "users", "never", "ever", "every", "river", "server", "servers",
        "cover", "hover", "under", "order", "border", "folder", "holder", "render", "remove",
        "move", "save", "have", "give", "live", "love", "above", "five", "drive", "derive",
        "here", "there", "where", "were", "more", "core", "store", "before", "score",
        "sure", "pure", "cure", "future", "feature", "nature", "figure", "secure", "procedure",
        "fire", "wire", "hire", "tire", "desire", "require", "entire", "share", "spare", "care",
        "rare", "are", "were", "mere", "fore", "wore",
    ]

    public var words: Set<String>

    public init(extra: Set<String> = []) {
        words = Self.builtIn.union(extra.map { $0.lowercased() })
    }

    /// The built-in words and those in ~/.config/dau/english.txt.
    public static func load() -> EnglishWords {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/dau/english.txt")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return EnglishWords() }
        let extra = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        return EnglishWords(extra: Set(extra))
    }

    public func contains(_ word: String) -> Bool { words.contains(word.lowercased()) }
}
