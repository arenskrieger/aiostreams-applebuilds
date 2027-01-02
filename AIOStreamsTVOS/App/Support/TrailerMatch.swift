import Foundation

/// The title a trailer is for, as the page names it (`patches/web/0215`).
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
    /// How long ago it came out, in YouTube's English: "5 years ago".
    var age: String
    /// YouTube marks it as 4K.
    var uhd: Bool
}

/**
 * Whether a video YouTube's search lists is this title's trailer in a language, by what it says of itself. Only a
 * sure match counts, as the title already has a trailer from its metadata: the whole name, the year, and the
 * language, so a sequel, a remake, a game or another film whose name starts the same is never taken for it. A show's
 * has to be its first season's, or name none: a later one gives away the ones before.
 */
struct TrailerMatch {
    /// The page's language, `pt-br`.
    private let code: String
    /// What to search for after the title's name, and the country to search in. Without it the language's own aren't
    /// searched for, only English ones, and its words tell that the metadata's trailer is in it already.
    let search: String?
    let region: String
    /// An upload that says one of these is in the language.
    private let spoken: Set<String>
    /// One that says one of these isn't, though it says it's in the language: the original with subtitles, where
    /// the country dubs, or another country's.
    private let refused: Set<String>
    /// Words of the language itself, which a trailer in it can have without saying so: "Trailer Ufficiale".
    private let local: Set<String>
    /// Its letters, where it has its own.
    private let script: ClosedRange<Character>?
    /// Of no other language, by what it says, rather than of this one.
    let english: Bool
    /// Its country dubs films, so one that plays in another language isn't its.
    let dubs: Bool

    private init(_ code: String, _ search: String?, in region: String, spoken: String, refused: String = "", local: String = "",
                 script: ClosedRange<Character>? = nil, english: Bool = false, dubs: Bool = false) {
        self.code = code
        self.search = search
        self.region = region
        self.spoken = Self.set(spoken)
        self.refused = Self.set(refused)
        self.local = Self.set(local)
        self.script = script
        self.english = english
        self.dubs = dubs
    }

    /// A language code YouTube gives (`de-DE`) is this language's, in any country.
    func isCode(_ other: String) -> Bool { Self.base(other) == Self.base(code) }

    private static func base(_ code: String) -> String {
        let base = String(code.lowercased().prefix { $0 != "-" && $0 != "_" })
        return ["no": "nb", "iw": "he", "in": "id"][base] ?? base
    }

    /// The words in `text` as the uploads' are read (`pieces`).
    private static func set(_ text: String) -> Set<String> { Set(pieces(text).map(\.word)) }

    /// English: uploads seldom say so, so one is that says it's in no other language.
    static let english = TrailerMatch("en", "official trailer", in: "US", spoken: "", english: true)

    /// By the page's language.
    private static let languages = [
        english,
        TrailerMatch("de", "Trailer German Deutsch", in: "DE", spoken: "deutsch deutscher deutsche german germany",
                     refused: "ut omu omdu untertitel untertiteln subbed", local: "offizieller staffel kino ab", dubs: true),
        TrailerMatch("fr", "bande-annonce VF", in: "FR", spoken: "vf vff vfq français française french",
                     refused: "vo vost vostfr vosta sous", local: "bande annonce officiel officielle saison cinéma", dubs: true),
        TrailerMatch("es", "tráiler español", in: "ES", spoken: "español española castellano doblado doblada latino spanish",
                     refused: "sub subs subt subtitulado subtitulada subtítulos vose vos",
                     local: "oficial temporada cines estreno próximamente", dubs: true),
        TrailerMatch("it", "trailer italiano", in: "IT", spoken: "italiano italiana ita italian ufficiale",
                     refused: "sub subs subita sottotitoli sottotitolato sottotitolata subtitled", local: "stagione", dubs: true),
        TrailerMatch("pt-br", "trailer dublado", in: "BR",
                     spoken: "dublado dublada dublagem legendado legendada brasileiro brasil",
                     refused: "portugal", local: "oficial temporada cinemas"),
        TrailerMatch("pt", nil, in: "PT", spoken: "português portuguesa portugal dobrado dobrada",
                     refused: "br brasil brasileiro dublado dublada", local: "oficial legendado temporada cinemas"),
        TrailerMatch("pl", "zwiastun PL", in: "PL", spoken: "zwiastun polski polska dubbing lektor napisy",
                     local: "oficjalny sezon kinach"),
        TrailerMatch("tr", "fragman Türkçe", in: "TR", spoken: "fragman fragmanı türkçe altyazılı dublaj dublajlı",
                     local: "resmi sezon sinemalarda"),
        TrailerMatch("ru", "трейлер дублированный", in: "RU",
                     spoken: "русский русская русском дублированный дублированном дубляж дублированные рус russian",
                     refused: "субтитры субтитрами субтитрах укр український українською", local: "", script: "а"..."я", dubs: true),
        TrailerMatch("nl", nil, in: "NL", spoken: "nederlands nederlandse ondertiteld nagesynchroniseerd dutch",
                     local: "officiële bioscoop seizoen"),
        TrailerMatch("sv", nil, in: "SE", spoken: "svensk svenska svenskt swedish", refused: "finsk norsk dansk",
                     local: "officiell bio säsong"),
        TrailerMatch("nb", nil, in: "NO", spoken: "norsk norske norwegian", refused: "svensk dansk",
                     local: "offisiell kino sesong"),
        TrailerMatch("fi", nil, in: "FI", spoken: "suomi suomeksi suomenkielinen traileri tekstitys finnish",
                     local: "virallinen elokuvateattereissa kausi"),
        TrailerMatch("el", nil, in: "GR", spoken: "ελληνικοί ελληνικά ελληνικούς υπότιτλοι υπότιτλους τρέιλερ τρέηλερ greek",
                     script: "α"..."ω"),
        TrailerMatch("ro", nil, in: "RO", spoken: "subtitrat subtitrare română dublat romanian",
                     local: "oficial sezonul cinema"),
        TrailerMatch("sl", nil, in: "SI", spoken: "napovednik slovenski slovenskimi podnapisi podnapisih sinhroniziran slovenian",
                     local: "kinu sezona"),
        TrailerMatch("ca", nil, in: "ES", spoken: "català catalan doblat", local: "oficial"),
        TrailerMatch("he", nil, in: "IL", spoken: "טריילר הטריילר קדימון מתורגם מדובב", script: "א"..."ת"),
        TrailerMatch("ar", nil, in: "SA", spoken: "إعلان الإعلان اعلان الاعلان تريلر التريلر مترجم مدبلج",
                     refused: "فارسی فارسي دوبله زیرنویس", script: "ء"..."ي"),
        TrailerMatch("id", nil, in: "ID", spoken: "indo indonesia", local: "resmi bioskop"),
        TrailerMatch("ms", nil, in: "MY", spoken: "melayu sarikata", refused: "indo indonesia", local: "rasmi pawagam"),
        TrailerMatch("vi", nil, in: "VN", spoken: "vietsub việt thuyết lồng", local: "chính mùa"),
        TrailerMatch("zh", nil, in: "SG", spoken: "预 預", refused: "日", script: "一"..."龥"),
    ]

    static func words(for language: String) -> TrailerMatch? {
        let code = language.lowercased().replacingOccurrences(of: "_", with: "-")
        return languages.first { $0.code == code } ?? languages.first { $0.code == base(code) }
    }

    func accepts(_ upload: TrailerUpload, for title: TrailerTitle) -> Bool {
        guard (40...330).contains(upload.seconds), title.year > 1900 else { return false }
        let pieces = Self.pieces(upload.title)
        let said = Set(pieces.map(\.word))
        let names = [title.name, title.original].compactMap { $0 }.map(Self.pieces).filter { !$0.isEmpty }
        // Its own words, other than those of the title's name.
        let others = said.subtracting(names.joined().map(\.word))
        guard english ? isSpoken(in: upload.title, besides: title) : !others.isDisjoint(with: spoken),
              others.isDisjoint(with: refused), others.isDisjoint(with: Self.elsewhere),
              others.contains(where: Self.isTrailer), others.isDisjoint(with: Self.otherThanTrailers),
              !Self.otherChannels.contains(where: upload.channel.lowercased().contains) else { return false }
        if title.series, Self.laterSeason(pieces.map(\.word)) { return false }
        // The year it names, other than one in the title itself (1917, Blade Runner 2049), else when it came out.
        let years = others.compactMap(Int.init).filter { (1900...2100).contains($0) }
        guard years.isEmpty ? Self.cameOut(upload.age, for: title) : years.contains(where: { abs($0 - title.year) <= 1 })
        else { return false }
        // A film's number in its series, which the title's own name may leave out (Star Wars 7: Das Erwachen der
        // Macht), only where the name has more to go by and the year is its own.
        let numbered = !title.series && years.contains(title.year)
        return names.contains { name in
            Self.names(pieces, name) || numbered && name.contains(where: \.starts) && Self.names(Self.withoutNumber(pieces), name)
        }
    }

    /// The upload's language, by its title alone: for the metadata's own trailer, whose language nobody says.
    func isSpoken(in upload: String, besides title: TrailerTitle) -> Bool {
        let words = Self.pieces(upload).map(\.word)
        let said = Set(words).subtracting([title.name, title.original].compactMap { $0 }.flatMap { Self.pieces($0).map(\.word) })
        if english {
            return said.isDisjoint(with: Self.foreign) && !said.contains { word in word.contains { $0.isLetter && !$0.isASCII } }
        }
        guard said.isDisjoint(with: refused) else { return false }
        if let script, said.contains(where: { word in word.contains(where: script.contains) }) { return true }
        // "Offizieller Trailer", or "Prime Video DE" at the end.
        return !said.isDisjoint(with: spoken.union(local)) || words.last.map { $0 == region.lowercased() } ?? false
    }

    /// Came out as the title did, from the year before: a film's any trailer then, a show's first season's.
    static func cameOut(_ age: String, for title: TrailerTitle, now: Date = Date()) -> Bool {
        let words = age.split(separator: " ")
        guard words.count > 1, let count = Int(words[0]) else { return false }
        let year = 1970 + now.timeIntervalSince1970 / 31_556_952
        // "5 years ago" is from five to almost six.
        let (oldest, newest): (Double, Double)
        switch words[1].prefix(4) {
        case "year": (oldest, newest) = (year - Double(count) - 1, year - Double(count))
        case "mont": (oldest, newest) = (year - Double(count + 1) / 12, year - Double(count) / 12)
        default: (oldest, newest) = (year, year)
        }
        let first = Double(title.year - 1), end = Double(title.year + 1)
        // A show's next season can come a year later, so its more likely half has to be in time.
        return title.series ? (first..<end).contains((oldest + newest) / 2) : oldest < end && newest > first
    }

    /// Any other language's words, in an English trailer's place.
    private static let foreign: Set<String> = languages.reduce(into: elsewhere.union(trailers).subtracting(["trailer"])) {
        $0.formUnion($1.spoken.union($1.refused).union($1.local))
    }.subtracting(["cinema", "cinemas", "ab"])

    /// Languages the page doesn't come in, and dubs of any.
    private static let elsewhere = set("""
        hindi tamil telugu malayalam kannada bengali bangla urdu punjabi marathi thai korean japanese mandarin cantonese
        ukrainian hungarian magyar czech česky český slovak danish dansk croatian serbian bulgarian tagalog filipino
        """)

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
            .lowercased().replacingOccurrences(of: "ı", with: "i")
        for character in plain {
            if ("一"..."龥").contains(character) {
                // Chinese has no spaces: each of its characters is a word.
                end()
                word.append(character)
                end()
            } else if character.isLetter || character.isNumber {
                word.append(character)
            } else if "'’‘`´".contains(character) {
                continue
            } else {
                end()
                if ":-–—|".contains(character) { starts = true }
            }
        }
        end()
        // "Part Two", "Parte dos" and "Deuxième partie" are all 2.
        var kept: [Piece] = []
        for (index, piece) in pieces.enumerated() {
            if ["and", "und"].contains(piece.word) { continue }
            func part(_ near: Int) -> Bool { pieces.indices.contains(near) && parts.contains(pieces[near].word) }
            func number(_ near: Int) -> Int? {
                guard pieces.indices.contains(near) else { return nil }
                return (Int(pieces[near].word) ?? partNumbers[pieces[near].word]).flatMap { $0 < 100 ? $0 : nil }
            }
            if parts.contains(piece.word), number(index + 1) != nil || partNumbers[index > 0 ? pieces[index - 1].word : ""] != nil {
                continue
            }
            var piece = piece
            if let number = partNumbers[piece.word], part(index - 1) || part(index + 1) { piece.word = String(number) }
            // The colon before "Part" is the number's now.
            if part(index - 1), pieces[index - 1].starts, Int(piece.word) != nil { piece.starts = true }
            kept.append(piece)
        }
        return kept
    }

    private static let parts: Set<String> = [
        "part", "teil", "kapitel", "chapter", "vol", "volume", "episode", "parte", "partie", "czesc", "bolum", "часть",
        "deel", "del", "osa", "partea", "phan", "bagian", "bahagian",
    ]

    /// Numbers as words, read as such only beside "part", as "due" or "to" alone can be another word.
    private static let partNumbers: [String: Int] = {
        var numbers: [String: Int] = [:]
        for words in ["un uno une premiere prima primeira primera pierwsza bir первая een ett en yksi",
                      "deux deuxieme dos segunda due seconda dois druga iki вторая twee tva to kaksi doi hai dua",
                      "trois troisieme tres tercera tre terza terceira trzecia uc третья drie kolme trei ba tiga"] {
            let number = numbers.values.max() ?? 0
            for word in words.split(separator: " ") { numbers[String(word)] = number + 1 }
        }
        return numbers
    }()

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

    /// The word for it, and with "bande annonce" two.
    private static let trailers = set("""
        trailer fragman fragmanı zwiastun traileri трейлер τρέιλερ τρέηλερ napovednik טריילר הטריילר קדימון
        إعلان الإعلان اعلان الاعلان تريلر التريلر 预 預 bande
        """)

    private static func isTrailer(_ word: String) -> Bool { word.hasSuffix("trailer") || trailers.contains(word) }

    private static let seasons = set("""
        staffel season saison temporada stagione sezon сезон seizoen säsong sesong kausi σεζόν sezonul sezona עונה الموسم
        musim mùa 季
        """)

    /// What follows the name in a trailer's title.
    private static let after: Set<String> = languages.reduce(into: trailers.union(seasons).union([
        "trailer", "official", "offizieller", "offizielle", "offiziell", "original", "originaler", "neuer", "neue", "new",
        "finaler", "finale", "final", "letzter", "erster", "langer", "exklusiver", "exclusive", "main", "extended",
        "remastered", "german", "deutsch", "deutscher", "staffel", "season", "imax", "kino", "4k", "uhd", "hd",
        "nouvelle", "premiere", "derniere", "ultimo", "nuevo", "nuovo", "novo", "nowy", "yeni", "ilk", "новый", "финальный",
        "официальный", "film", "theatrical", "redband", "red",
    ])) { $0.formUnion($1.spoken.union($1.local)) }

    /// Videos about a title, or parts of it, that say "trailer" too.
    private static let otherThanTrailers = set("""
        teaser clip clips szene szenen reaction reaktion review kritik analyse analysis breakdown erklärt fan fantrailer
        fanmade concept konzept parodie parody recut honest gameplay videospiel launch story minuten minutes making
        featurette interview spin spinoff soundtrack song recap spot ki ai compilation trailers news
        scene scenes deleted opening explained ending announcement modern mashup leaked reactions bloopers
        extrait extraits coulisses critique réaction originale concepto escena escenas reseña crítica reacción análisis
        scena recensione reazione conceito cena cenas reação recenzja reakcja sahne inceleme tepki
        тизер тизера обзор реакция сцена отрывок разбор концепт фанатский τίζερ טיזר تشويقي 先
        """)

    private static let otherChannels = ["gamecheck", "gaming", "reaction", "concept", "fan trailer"]

    private static let lastSeason = set("""
        finale final letzte neue new finał ultima última dernière nouvelle nueva nuova nova last ostatni ostatniego son yeni
        последний новый laatste nieuwe sista
        """)

    /// A season after the first: "Staffel 2", "2. Staffel", "2ª temporada", "Finale Staffel".
    private static func laterSeason(_ words: [String]) -> Bool {
        /// 2 of "2", "2nd" and "2ª".
        func number(_ word: String) -> Int? {
            let digits = word.prefix { $0.isASCII && $0.isNumber }
            return word.count - digits.count <= 2 ? Int(digits) : nil
        }
        return words.enumerated().contains { index, word in
            if let match = word.range(of: #"^[st](eason)?0*([2-9]|[1-9]\d)(e\d+)?$"#, options: .regularExpression) { return !match.isEmpty }
            guard seasons.contains(word) else { return false }
            let near = [index > 0 ? words[index - 1] : "", index + 1 < words.count ? words[index + 1] : ""]
            return near.contains { number($0).map { (2...99).contains($0) } ?? lastSeason.contains($0) }
        }
    }
}
