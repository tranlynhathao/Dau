import Foundation

/// English words that Telex would turn into Vietnamese-looking text ("test" → "tét"): when one of
/// them is typed, the word is written as typed. Most English words never need this, since a word
/// that cannot be Vietnamese stays as typed anyway ("commit", "status", "nvim").
///
/// Words whose Telex form is common Vietnamese are left out on purpose: "six" (sĩ), "max" (mã),
/// "mix" (mĩ), "set" (sét), "box" (bõ). A word on the list that also spells a whole Vietnamese
/// syllable ("as" / "á", "its" / "ít") is settled by the words before it: see `prefersEnglish`.
/// Add your own in ~/.config/dau/english.txt, one word per line.
public struct EnglishWords: Sendable {
    public static let builtIn: Set<String> = [
        "is", "if", "of", "or", "us", "as", "its", "this", "own", "yes", "has", "was", "his", "hers", "does",
        "goes", "uses",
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

    /// Built-in words that are English even when they also spell a Vietnamese syllable: the
    /// Vietnamese reading is rare next to the English one ("test" / "tét").
    public static let alwaysEnglish: Set<String> = ["test"]

    /// Built-in words whose Vietnamese reading is common enough to win when nothing around
    /// says English ("á", "há miệng", "hí hửng").
    public static let leansVietnamese: Set<String> = ["as", "has", "his", "its"]

    /// Built-in words that are everyday Vietnamese ("á", "ít"): they stay Vietnamese after an
    /// English term too ("cái harness á", "model ít tham số"), and turn English only inside
    /// English prose ("it is as", "it has its own").
    public static let everydayVietnamese: Set<String> = ["as", "its"]

    /// Built-in words that are English grammar, not terms a Vietnamese sentence borrows: after
    /// one of them the text is English prose. A term ("test", "folder", "figure") is not.
    public static let grammar: Set<String> = [
        "is", "if", "of", "or", "us", "as", "its", "this", "own", "has", "was", "his", "hers",
        "does", "goes", "are", "were", "have", "here", "there", "where", "must", "more", "most",
        "never", "ever", "every",
    ]

    /// Plain words that spell a Vietnamese syllable but are almost never one on their own:
    /// after them, a word that could be either is taken as English ("it has its own").
    public static let englishCues: Set<String> = ["it", "on", "at", "by", "my", "he", "own"]

    public private(set) var words: Set<String>
    /// The user's own words (~/.config/dau/english.txt): always English.
    public private(set) var user: Set<String>
    /// Length of the longest word on the list: a longer word is not on it.
    public private(set) var longest: Int

    public init(extra: Set<String> = []) {
        user = Set(extra.map { $0.lowercased() })
        words = Self.builtIn.union(user)
        longest = words.reduce(0) { max($0, $1.count) }
    }

    /// How an English word that also spells a Vietnamese syllable is settled.
    public func prefersEnglish(_ word: String, after context: Language) -> Bool {
        let w = word.lowercased()
        if user.contains(w) || Self.alwaysEnglish.contains(w) { return true }
        switch context {
        case .english: return true
        case .vietnamese: return false
        case .term: return !Self.everydayVietnamese.contains(w)
        case .unknown: return !Self.leansVietnamese.contains(w)
        }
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

/// Which language the words just before the cursor were written in.
public enum Language: Sendable {
    case unknown
    case vietnamese
    /// English prose: the word before is English grammar ("it", "is", "has").
    case english
    /// A word that is not Vietnamese and is not English grammar: a name or a term, as often
    /// inside a Vietnamese sentence ("cái harness") as inside an English one.
    case term
}
