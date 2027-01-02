import Foundation

/// The title a trailer is for, as the page names it (`patches/web/0216`).
struct TrailerTitle {
    /// In the page's language, and the title's own.
    var name: String
    var original: String?
    var year: Int
    var series: Bool
    /// The page's language, `de`.
    var language: String
}

/// A video YouTube's search lists.
struct TrailerUpload {
    var id: String
    var title: String
    var channel: String
    var seconds: Int
}

/**
 * Whether a video YouTube's search lists is this title's trailer in the page's language, by what it says of
 * itself. Only a sure match counts, as the title already has a trailer from its metadata: the whole name, the
 * year, and the language, so a sequel, a remake, a game or another film whose name starts the same is never
 * taken for it. A show's has to be its first season's, or name none: a later one gives away the ones before.
 */
struct TrailerMatch {
    /// What to search for after the title's name.
    let search: String
    /// An upload that says so is in the language.
    private let spoken: Set<String>
    /// An upload that says so is another language's with subtitles.
    private let subtitled: Set<String>

    /// The languages whose uploads say so in words known here. Any other keeps the metadata's trailer.
    private static let languages: [String: TrailerMatch] = [
        "de": TrailerMatch(search: "Trailer German Deutsch",
                           spoken: ["deutsch", "deutscher", "deutsche", "german", "germany"],
                           subtitled: ["ut", "omu", "omdu", "untertitel", "untertiteln", "subbed"]),
    ]

    static func words(for language: String) -> TrailerMatch? {
        languages[String(language.lowercased().prefix { $0 != "-" && $0 != "_" })]
    }

    func accepts(_ upload: TrailerUpload, for title: TrailerTitle) -> Bool {
        guard (40...330).contains(upload.seconds), title.year > 1900 else { return false }
        let pieces = Self.pieces(upload.title)
        let said = Set(pieces.map(\.word))
        let names = [title.name, title.original].compactMap { $0 }.map(Self.pieces).filter { !$0.isEmpty }
        let named = Set(names.joined().map(\.word))
        guard !said.isDisjoint(with: spoken), said.isDisjoint(with: subtitled),
              said.contains(where: { $0.hasSuffix("trailer") }),
              said.subtracting(named).isDisjoint(with: Self.otherThanTrailers),
              !Self.otherChannels.contains(where: upload.channel.lowercased().contains) else { return false }
        // The year it names, other than one in the title itself (1917, Blade Runner 2049).
        let years = said.subtracting(named).compactMap(Int.init).filter { (1900...2100).contains($0) }
        guard years.contains(where: { abs($0 - title.year) <= 1 }) else { return false }
        if title.series, Self.laterSeason(pieces.map(\.word)) { return false }
        // A film's number in its series, which the title's own name may leave out (Star Wars 7: Das Erwachen der
        // Macht), only where the name has more to go by and the year is its own.
        let numbered = !title.series && years.contains(title.year)
        return names.contains { name in
            Self.names(pieces, name) || numbered && name.contains(where: \.starts) && Self.names(Self.withoutNumber(pieces), name)
        }
    }

    /// The upload's language, by its title alone: for the metadata's own trailer, whose language nobody says.
    func isSpoken(in title: String) -> Bool {
        let words = Self.pieces(title).map(\.word)
        let said = Set(words)
        // "Offizieller Trailer", or "Prime Video DE" at the end.
        return (!said.isDisjoint(with: spoken.union(["offizieller"])) || words.last == "de") && said.isDisjoint(with: subtitled)
    }

    // MARK: Words

    /// A word of a title, in plain lower case, and whether a colon, dash or bar comes before it.
    struct Piece: Equatable {
        var word: String
        var starts: Bool
    }

    /// The title's words as both sides can be compared: no accents, apostrophes or "and", numbers as digits,
    /// and "Part Two" as 2.
    static func pieces(_ text: String) -> [Piece] {
        var pieces: [Piece] = []
        var word = ""
        var starts = false
        func end() {
            guard !word.isEmpty else { return }
            pieces.append(Piece(word: numbers[word] ?? word, starts: starts && !pieces.isEmpty))
            word = ""
            starts = false
        }
        let plain = text.replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
        for character in plain {
            if character.isLetter || character.isNumber {
                word.append(character)
            } else if "'’‘`´".contains(character) {
                continue
            } else {
                end()
                if ":-–—|".contains(character) { starts = true }
            }
        }
        end()
        var kept: [Piece] = []
        for (index, piece) in pieces.enumerated() {
            if ["and", "und"].contains(piece.word) { continue }
            let next = index + 1 < pieces.count ? pieces[index + 1].word : ""
            if parts.contains(piece.word), Int(next).map({ $0 < 100 }) ?? false { continue }
            kept.append(piece)
        }
        return kept
    }

    private static let parts: Set<String> = ["part", "teil", "kapitel", "chapter", "vol", "volume", "episode"]

    private static let numbers: [String: String] = {
        var numbers = ["ii": "2", "iii": "3", "iv": "4", "v": "5", "vi": "6", "vii": "7", "viii": "8", "ix": "9", "x": "10"]
        for words in [["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"],
                      ["eins", "zwei", "drei", "vier", "funf", "sechs", "sieben", "acht", "neun", "zehn"]] {
            for (index, word) in words.enumerated() { numbers[word] = String(index + 1) }
        }
        return numbers
    }()

    /// The upload names it: the name's words in a row, from the start or after a colon or dash (STAR WARS: Andor),
    /// and then what a trailer's title goes on with rather than more of a longer name.
    private static func names(_ upload: [Piece], _ name: [Piece]) -> Bool {
        let words = name.map(\.word)
        guard upload.count > words.count else { return false }
        for start in 0..<(upload.count - words.count) where start == 0 || upload[start].starts {
            guard !upload[..<start].contains(where: { after.contains($0.word) }) else { return false }
            guard upload[start..<(start + words.count)].map(\.word) == words else { continue }
            let next = upload[start + words.count].word
            if after.contains(next) || next.hasSuffix("trailer") || Int(next).map({ $0 > 1900 }) ?? false { return true }
        }
        return false
    }

    /// Without a number right before a colon or dash: STAR WARS 7: Das Erwachen der Macht.
    private static func withoutNumber(_ pieces: [Piece]) -> [Piece] {
        pieces.enumerated().filter { index, piece in
            !(index > 0 && index + 1 < pieces.count && pieces[index + 1].starts && Int(piece.word).map { $0 < 100 } ?? false)
        }.map(\.element)
    }

    /// What follows the name in a trailer's title.
    private static let after: Set<String> = [
        "trailer", "official", "offizieller", "offizielle", "offiziell", "original", "originaler", "neuer", "neue", "new",
        "finaler", "finale", "final", "letzter", "erster", "langer", "exklusiver", "exclusive", "main", "extended",
        "remastered", "german", "deutsch", "deutscher", "staffel", "season", "imax", "kino", "4k", "uhd", "hd",
    ]

    /// Videos about a title, or parts of it, that say "trailer" too.
    private static let otherThanTrailers: Set<String> = [
        "teaser", "clip", "clips", "szene", "szenen", "reaction", "reaktion", "review", "kritik", "analyse", "analysis",
        "breakdown", "erklart", "fan", "fantrailer", "fanmade", "concept", "konzept", "parodie", "parody", "recut",
        "honest", "gameplay", "videospiel", "launch", "story", "minuten", "minutes", "making", "featurette",
        "interview", "spin", "spinoff", "soundtrack", "song", "recap", "spot", "ki", "ai", "compilation", "trailers",
    ]

    private static let otherChannels = ["gamecheck", "gaming", "reaction", "concept", "fan trailer"]

    /// A season after the first: "Staffel 2", "2. Staffel", "Finale Staffel".
    private static func laterSeason(_ words: [String]) -> Bool {
        let seasons: Set<String> = ["staffel", "season"]
        return words.enumerated().contains { index, word in
            if let match = word.range(of: #"^s(eason)?0*([2-9]|[1-9]\d)(e\d+)?$"#, options: .regularExpression) { return !match.isEmpty }
            guard seasons.contains(word) else { return false }
            let near = [index > 0 ? words[index - 1] : "", index + 1 < words.count ? words[index + 1] : ""]
            return near.contains { Int($0).map { (2...99).contains($0) } ?? ["finale", "final", "letzte", "neue"].contains($0) }
        }
    }
}
