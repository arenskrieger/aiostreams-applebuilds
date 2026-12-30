import Foundation

/// Who is signed in, as the page tells it (`library-account`): Siri asks for titles with no page to ask.
struct LibraryAccount: Codable, Equatable {
    let server: String
    let user: String
    /// The `Authorization` header the page's own requests carry.
    let authorization: String

    init(server: String, user: String, authorization: String) {
        self.server = server
        self.user = user
        self.authorization = authorization
    }

    init?(_ message: [String: Any]) {
        guard let server = message["server"] as? String, let user = message["user"] as? String,
              let authorization = message["authorization"] as? String, URL(string: server)?.host != nil, !user.isEmpty
        else { return nil }
        self.init(server: server, user: user, authorization: authorization)
    }
}

/// A film, a show or an episode as the server lists it.
struct LibraryTitle: Equatable {
    private(set) var id: String
    let name: String
    let isShow: Bool
    let isEpisode: Bool
    let isChannel: Bool
    let isPlaylist: Bool
    let year: Int?
    let overview: String?
    private(set) var genres: [String]
    let rating: String?
    let released: Date?
    /// When it airs, to the second.
    let airs: Date?
    private(set) var runtime: TimeInterval?
    let poster: URL?
    /// Where it was stopped.
    let resumeMs: Int
    let watched: Bool
    /// An episode's season, and its number in it; a season's own number is the second.
    let season: Int?
    let episode: Int?
    let showId: String?
    let showName: String?
    /// A documentary, as a making-of or a reunion is, or a short: not a film of a series, whatever its name.
    var isExtra: Bool {
        // A show's length is an episode's, and its being a documentary says nothing of a film series.
        if isShow { return false }
        if let runtime, runtime < 40 * 60 { return true }
        return genres.contains { genre in Self.documentary.contains { TitleLookup.plain(genre).hasPrefix($0) } }
    }
    /// The genre in the page's languages, as servers name it in their own: "Documentary", "Documental", "Dokumentarfilm".
    private static let documentary = ["document", "dokument", "ντοκιμαντέρ", "belgesel", "纪录", "紀錄", "وثائقي"].map(TitleLookup.plain)
    /// A live channel's, as its list numbers it.
    let channelNumber: String?
    let favourite: Bool

    init?(_ item: [String: Any], server: String) {
        guard let id = item["Id"] as? String, !id.isEmpty, let name = item["Name"] as? String, !name.isEmpty else { return nil }
        self.id = id
        self.name = name
        isShow = item["Type"] as? String == "Series"
        isEpisode = item["Type"] as? String == "Episode"
        isChannel = item["Type"] as? String == "TvChannel"
        isPlaylist = item["Type"] as? String == "Playlist"
        channelNumber = item["ChannelNumber"] as? String
        favourite = ((item["UserData"] as? [String: Any])?["IsFavorite"] as? NSNumber)?.boolValue ?? false
        year = (item["ProductionYear"] as? NSNumber)?.intValue
        overview = (item["Overview"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        genres = item["Genres"] as? [String] ?? []
        rating = item["OfficialRating"] as? String
        released = (item["PremiereDate"] as? String).flatMap { Self.date($0, "yyyy-MM-dd") }
        airs = (item["PremiereDate"] as? String).flatMap { Self.date($0, "yyyy-MM-dd'T'HH:mm:ss") } ?? released
        runtime = (item["RunTimeTicks"] as? NSNumber).map { $0.doubleValue / 10_000_000 }.flatMap { $0 > 0 ? $0 : nil }
        let tag = (item["ImageTags"] as? [String: Any])?["Primary"] as? String
        poster = tag.flatMap {
            URL(string: "\(server)/Items/\(TitleLookup.encoded(id))/Images/Primary?maxWidth=200&tag=\(TitleLookup.encoded($0))")
        }
        let ticks = ((item["UserData"] as? [String: Any])?["PlaybackPositionTicks"] as? NSNumber)?.int64Value ?? 0
        resumeMs = Int(max(0, ticks / 10_000))
        watched = ((item["UserData"] as? [String: Any])?["Played"] as? NSNumber)?.boolValue ?? false
        season = (item["ParentIndexNumber"] as? NSNumber)?.intValue
        episode = (item["IndexNumber"] as? NSNumber)?.intValue
        showId = item["SeriesId"] as? String
        showName = item["SeriesName"] as? String
    }

    /// With what the server's own page of it says of its kind and length.
    func described(by full: LibraryTitle) -> LibraryTitle {
        var film = self
        if !full.genres.isEmpty { film.genres = full.genres }
        film.runtime = full.runtime ?? runtime
        return film
    }

    /// A playlist with an id that has all it's played by, as Siri hands back only that.
    func playlist(shuffled: Bool) -> LibraryTitle {
        var playlist = self
        playlist.id = TitleLookup.playlistId(id, shuffled: shuffled, name: name)
        return playlist
    }

    /// As much as the format has: servers write the time with more digits than the system's reader takes.
    private static func date(_ text: String, _ format: String) -> Date? {
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.timeZone = TimeZone(identifier: "UTC")
        day.dateFormat = format
        return day.date(from: String(text.prefix(format.filter { $0 != "'" }.count)))
    }
}

/**
 * An episode or a season of a show, taken apart: "Smallville season 2 episode 1", "S2E1 of Smallville", "the fifth episode of
 * Smallville", "the season 2 finale of Smallville", "a random episode of Smallville" and "season two of Smallville".
 */
struct EpisodeRequest: Equatable {
    enum Season: Equatable {
        case number(Int)
        /// The last that has started.
        case last
    }

    enum Pick: Equatable {
        /// Its number in the season, or in the whole show where no season was said.
        case number(Int)
        /// The last to air is 1, the one before it 2.
        case last(Int)
        case random
        /// The one to go on with, which a whole season is asked for as.
        case next
        /// The one before that.
        case watched
        case named(String)
    }

    let show: String
    let season: Season?
    let pick: Pick
    /// Only of those not watched.
    let unwatched: Bool
    /// Whether it can only be an episode or a season: "Star Wars Episode 4" and "Test Pilot" are films.
    let sure: Bool

    static let words = [
        "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen",
        "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty",
    ]
    private static let number = "(\\d{1,4}|" + words.sorted { $0.count > $1.count }.joined(separator: "|") + ")"
    // English, and what Spanish, Portuguese, Italian, French and German say.
    private static let seasonWord = "(?:season|series|temporada|stagione|saison|staffel)"
    private static let episodeWord = "(?:episode|ep|episodio|episódio|épisode|folge|capítulo|capitulo)"
    private static let the = "(?:\\b(?:the|an?|my)\\s+)?(?:\\bvery\\s+)?"
    private static let last = "(?:last|final|latest|newest|new|most\\s+recent)"
    private static let backwards = "(?:(\(Ordinal.words)|next)[\\s-]+to[\\s-]+last|penultimate)"
    private static let random = "(?:(?:any|some)\\s+random|random|any|some)"
    private static let fresh = "(?:unwatched|unseen|new)"

    init?(_ said: String) {
        var rest = said.replacingOccurrences(of: "’", with: "'")
        var season: Season?, pick: Pick?, unwatched = false, sure = true

        // "One I haven't seen" and "the last one I watched", said after the show or before it.
        if Self.take("(?:\\bthat\\s+)?\\bI(?:\\s+have|'ve)?\\s*(?:\\s+haven't|\\s+have\\s+not|\\s+never|\\s+not)\\s+(?:seen|watched)(?:\\s+yet)?\\b", from: &rest) != nil {
            unwatched = true
        }
        let mine = Self.take("(?:\\bthat\\s+)?\\bI\\s+(?:last\\s+)?(?:watched|saw|was\\s+watching)(?:\\s+last)?\\b", from: &rest) != nil

        // An episode's own name, which can have any of the words below.
        if let parts = Self.take("\\bepisode\\s+(?:called|named|titled)\\s+(\\S.*)$", from: &rest) {
            var name = parts[0] ?? ""
            season = Self.season(in: &name)
            if rest.split(separator: " ").allSatisfy({ ["the", "an", "a"].contains($0.lowercased()) }) {
                // "Red from Smallville"; "from" is the show's sooner than "of", which names have too.
                guard let cut = name.range(of: " from ", options: [.caseInsensitive, .backwards]) ?? name.range(of: " of ", options: .caseInsensitive)
                    ?? name.range(of: " in ", options: [.caseInsensitive, .backwards]) else { return nil }
                rest = String(name[cut.upperBound...])
                name = String(name[..<cut.lowerBound])
            } else { season = Self.season(in: &rest) ?? season }
            pick = .named(Self.trimmed(name))
        } else if let short = Self.take("\\bs(\\d{1,3})\\s*e(\\d{1,4})\\b", from: &rest) {
            (season, pick) = (short[0].flatMap(Self.number).map(Season.number), short[1].flatMap(Self.number).map(Pick.number))
        } else {
            season = Self.season(in: &rest)
            if let parts = Self.selected(Self.backwards, from: &rest) {
                pick = .last(parts[0].flatMap(Ordinal.number) ?? 2)
            } else if Self.selected("\(Self.random)(?:\\s+(\(Self.fresh)))?", from: &rest).map({ unwatched = unwatched || $0[0] != nil }) != nil {
                pick = .random
            } else if Self.selected("(?:next|first)(?:\\s+\(Self.fresh))|next|unwatched|unseen", from: &rest) != nil {
                pick = .next
            } else if Self.selected("previous", from: &rest) != nil {
                pick = .watched
            } else if Self.selected("\(Self.last)(?:\\s+aired)?", from: &rest) != nil {
                pick = mine ? .watched : .last(1)
            } else if let first = Self.selected(Ordinal.pattern, from: &rest)?[0].flatMap(Ordinal.number) {
                pick = .number(first)
            } else if let one = Self.take("\(Self.the)\\b\(Self.episodeWord)\\s+(?:number\\s+)?\(Self.number)\\b", from: &rest)?[0].flatMap(Self.number) {
                (pick, sure) = (.number(one), season != nil)
            } else if let parts = Self.take("\(Self.the)(?:\(season == nil ? "\\b" : "^\\s*(?:the\\s+)?")(season|series|show)(?:'s)?\\s+)?\\b(?:(finale)|premiere|opener|pilot)(?:\\s+episode)?(?=\\s*$|\\s+(?:of|from|for|in|to)\\b)", from: &rest)
                ?? (season == nil ? nil : Self.take("(?:^\\s*(?:the\\s+)?(season)\\s+)?\\b(?:(finale)|premiere|opener)\\b", from: &rest)) {
                sure = parts[0] != nil || season != nil || parts.joined
                pick = parts[1] == nil ? .number(1) : .last(1)
                // "The season premiere" is that of the season on now.
                if season == nil, parts[0]?.lowercased() == "season" { season = .last }
            } else if Self.take("^\\s*(?:an\\s+)?episodes?\\s+(?:of|from)(?=\\s)", from: &rest) != nil {
                pick = .next
            } else if let parts = Self.take("^\\s*(?:the\\s+)?(\\S.*?)\\s+episode\\s+(?:of|from)(?=\\s)", from: &rest), let name = parts[0] {
                // "The Dinner Party episode of The Office".
                (pick, sure) = (.named(name), season != nil)
            } else if mine, Self.take("\\b(?:the\\s+)?(?:last\\s+)?episode\\b", from: &rest) != nil {
                pick = .watched
            }
        }
        if unwatched, pick == .number(1) || pick == nil { pick = .next }
        guard season != nil || pick != nil else { return nil }
        show = Self.trimmed(rest)
        guard !show.isEmpty else { return nil }
        // A show's very first is its first season's, which takes one short list.
        self.season = season == nil && pick == .number(1) && sure ? .number(1) : season
        self.pick = pick ?? .next
        self.unwatched = unwatched
        self.sure = sure
    }

    private static func season(in text: inout String) -> Season? {
        if let one = take("\(the)\\b\(seasonWord)\\s+(?:number\\s+)?\(number)(?:'s)?\\b", from: &text)?[0].flatMap(number) { return .number(one) }
        if let one = take("\\bs(\\d{1,2})\\b(?=\\s+(?:finale|premiere|opener)\\b)", from: &text)?[0].flatMap(number) { return .number(one) }
        if let one = take("\(the)\\b\(Ordinal.pattern)\\s+(?:season|series(?!\\s+(?:finale|premiere)))(?:'s)?\\b", from: &text)?[0].flatMap(Ordinal.number) {
            return .number(one)
        }
        return take("\(the)\\b(?:\(last)|current)\\s+season(?:'s)?\\b", from: &text) == nil ? nil : .last
    }

    /// "The last episode", and "the last Smallville episode", which leaves the show's name.
    private static func selected(_ which: String, from text: inout String) -> Parts? {
        if let parts = take("\(the)\\b(?:\(which))(?:\\s+ever)?\\s+episodes?\\b", from: &text) { return parts }
        guard text.range(of: "^\\s*\(the)\\b(?:\(which))\\s+\\S.*\\s+episodes?\\s*$", options: [.regularExpression, .caseInsensitive]) != nil,
              let parts = take("^\\s*\(the)\\b(?:\(which))\\b", from: &text) else { return nil }
        _ = take("\\bepisodes?\\s*$", from: &text)
        return parts
    }

    /// For the log, which has no titles.
    var manner: String {
        let one = switch pick {
        case .number(let number): "episode \(number)"
        case .last(let back): back == 1 ? "the last episode" : "the last episode but \(back - 1)"
        case .random: "a random episode"
        case .next: "the next episode"
        case .watched: "the last episode watched"
        case .named: "an episode by name"
        }
        let of = switch season {
        case .number(let number): " of season \(number)"
        case .last: " of the last season"
        case nil: ""
        }
        return one + of + (unwatched ? ", unwatched" : "")
    }

    private static func number(_ said: String) -> Int? { Int(said) ?? words.firstIndex(of: said.lowercased()).map { $0 + 1 } }

    /// Without what joined it to the rest; a name can start with "From" or "In", so never all of it.
    private static func trimmed(_ text: String) -> String {
        var name = text.split { $0.isWhitespace || $0 == "," }.map(String.init).filter { $0 != "-" }
        while name.count > 1, ["of", "and", "'s"].contains(name[0].lowercased()) { name.removeFirst() }
        while name.count > 1, ["of", "from", "in", "and", "de", "the"].contains(name[name.count - 1].lowercased()) { name.removeLast() }
        return name.first.map { ["of", "'s"].contains($0) } == true && name.count == 1 ? "" : name.joined(separator: " ")
    }

    /// What a pattern's groups found, and whether a word like "of" came after it.
    private struct Parts {
        let groups: [String?]
        let joined: Bool
        subscript(at: Int) -> String? { at < groups.count ? groups[at] : nil }
    }

    /// Takes what the pattern finds out of the text, with the one word that joins it to what follows.
    private static func take(_ pattern: String, from text: inout String) -> Parts? {
        let joins = "(?:\\s+(of|from|in|for|to|and|de|di|da|do|von)(?=\\s))?"
        guard let regex = try? NSRegularExpression(pattern: "(?:\(pattern))" + joins, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let whole = Range(match.range, in: text) else { return nil }
        let groups = (1..<match.numberOfRanges).map { at in Range(match.range(at: at), in: text).map { String(text[$0]) } }
        text.replaceSubrange(whole, with: " ")
        return Parts(groups: Array(groups.dropLast()), joined: groups.last.flatMap { $0 } != nil)
    }
}

/// A film or a show in one of the lists that say what's meant by a name before the server is asked (`siri-titles`).
struct KnownTitle: Codable, Equatable {
    let id: String
    let name: String
    let isShow: Bool
    let year: Int?

    static func titles(_ items: Any?) -> [KnownTitle]? {
        (items as? [[String: Any]])?.compactMap { item in
            guard let id = item["id"] as? String, let name = item["name"] as? String, !id.isEmpty, !name.isEmpty else { return nil }
            return KnownTitle(id: id, name: name, isShow: (item["show"] as? NSNumber)?.boolValue ?? false, year: (item["year"] as? NSNumber)?.intValue)
        }
    }
}

/// Continue Watching and Next Up, the downloads, Upcoming and the favourites, in the order they're looked in.
struct KnownTitles: Codable, Equatable {
    /// Ids are one server's.
    let server: String
    var watching: [KnownTitle] = []
    var downloads: [KnownTitle] = []
    /// Shows with no more to play until the next one airs.
    var upcoming: [KnownTitle] = []
    var favourites: [KnownTitle] = []

    /// The lists the page has so far, over the ones kept.
    init?(_ message: [String: Any], over kept: KnownTitles?) {
        guard let server = message["server"] as? String, !server.isEmpty else { return nil }
        let old = kept?.server == server ? kept : nil
        self.server = server
        watching = KnownTitle.titles(message["watching"]) ?? old?.watching ?? []
        upcoming = KnownTitle.titles(message["upcoming"]) ?? old?.upcoming ?? []
        downloads = KnownTitle.titles(message["downloads"]) ?? old?.downloads ?? []
        favourites = KnownTitle.titles(message["favourites"]) ?? old?.favourites ?? []
    }
}

/// "First", "2nd", "twenty-first" and the like.
enum Ordinal {
    private static let small = [
        "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth",
        "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth", "twentieth",
    ]
    /// Any of them, with no group.
    static let words = "(?:\\d{1,4}(?:st|nd|rd|th)|twenty[\\s-](?:" + small.prefix(9).joined(separator: "|") + ")|(?:one\\s+)?hundredth|"
        + small.sorted { $0.count > $1.count }.joined(separator: "|") + ")"
    static let pattern = "(\(words))"

    static func number(_ said: String) -> Int? {
        let said = said.lowercased()
        if said.hasSuffix("hundredth") { return 100 }
        if said.hasPrefix("twenty"), let last = small.prefix(9).firstIndex(where: said.hasSuffix) { return 21 + last }
        return small.firstIndex(of: said).map { $0 + 1 } ?? Int(said.prefix { $0.isNumber })
    }
}

/// "The first Scream movie", "the second film in the Dune series", "the latest Scream movie" and "a random one", taken apart.
struct SequelRequest: Equatable {
    enum Pick: Equatable {
        case number(Int)
        /// The latest is 1, the one before it 2.
        case last(Int)
        case random
        /// The first not watched.
        case next
    }

    let series: String
    let pick: Pick

    init(series: String, pick: Pick) {
        self.series = series
        self.pick = pick
    }

    private static let which = "(?:the\\s+|an?\\s+)?(?:very\\s+)?(?:(\(Ordinal.words)|next)[\\s-]+to[\\s-]+last|(penultimate)|\(Ordinal.pattern)|(original)"
        + "|(latest|newest|last|final|new|most\\s+recent)|((?:any\\s+)?random|any)|(next(?:\\s+unwatched)?|(?:first\\s+)?unwatched))"

    init?(_ said: String) {
        let which = Self.which
        for pattern in [
            "^\(which)\\s+(\\S.*?)\\s+(?:movie|film)$",
            "^\(which)\\s+(?:movie|film)\\s+(?:of|in|from)\\s+(?:the\\s+)?(\\S.*?)(?:\\s+(?:series|franchise|movies|films|saga|trilogy))?$",
            "^\(which)\\s+of\\s+(?:the\\s+)?(\\S.*?)\\s+(?:movies|films)$",
        ] {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: said, range: NSRange(said.startIndex..., in: said)) else { continue }
            let part = { (at: Int) in Range(match.range(at: at), in: said).map { String(said[$0]) } }
            guard let name = part(8) else { continue }
            self.init(series: name, part)
            return
        }
        return nil
    }

    /// "The latest Scream" and "the newest Doctor Who", with neither "movie" nor "episode": what's meant is for the server's titles to say.
    init?(bare said: String) {
        guard let regex = try? NSRegularExpression(pattern: "^\(Self.which)\\s+(\\S.*)$", options: .caseInsensitive),
              let match = regex.firstMatch(in: said, range: NSRange(said.startIndex..., in: said)) else { return nil }
        let part = { (at: Int) in Range(match.range(at: at), in: said).map { String(said[$0]) } }
        // "Any" and "original" are more often a title's, or `VersionRequest`'s.
        guard let name = part(8), part(4) == nil, part(6)?.lowercased() != "any" else { return nil }
        self.init(series: name, part)
    }

    private init(series: String, _ part: (Int) -> String?) {
        self.series = series
        if let number = part(3).flatMap(Ordinal.number) { pick = .number(number) }
        else if part(4) != nil { pick = .number(1) }
        else if part(5) != nil { pick = .last(1) }
        else if part(6) != nil { pick = .random }
        else if part(7) != nil { pick = .next }
        else { pick = .last(part(1).flatMap(Ordinal.number) ?? 2) }
    }

    /// "John Wick 4", for a film that isn't called just that.
    init?(numbered said: String) {
        let words = said.split(separator: " ")
        guard words.count > 1, let number = Int(TitleLookup.digits(String(words[words.count - 1]))), (1...30).contains(number) else { return nil }
        self.init(series: words.dropLast().joined(separator: " "), pick: .number(number))
    }
}

/// "The original Dune movie", "the Cinderella reboot" and "the remake of RoboCop": one of several of a name, taken apart.
struct VersionRequest: Equatable {
    let title: String
    let kind: TitleLookup.Kind?
    /// The first made, else one made again.
    let isOriginal: Bool

    init?(_ said: String) {
        let again = "(?:reboot|remake|re-make|new\\s+version|newer\\s+version)", kinds = "(?:\\s+(?:movie|film|(?:tv\\s+)?(?:show|series)))?"
        for (pattern, isOriginal) in [
            ("^(?:the\\s+)?original(?:\\s+version\\s+of)?\\s+(\\S.*)$", true),
            ("^(?:the\\s+|an?\\s+)?\(again)\\s+of\\s+(\\S.*)$", false),
            ("^(?:the\\s+)?(\\S.*?\\s+)\(again)(\(kinds))$", false),
        ] {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: said, range: NSRange(said.startIndex..., in: said)) else { continue }
            let name = (1..<match.numberOfRanges).compactMap { Range(match.range(at: $0), in: said).map { String(said[$0]).trimmingCharacters(in: .whitespaces) } }
                .filter { !$0.isEmpty }.joined(separator: " ")
            // "The original movie in the Scream series" is its first, and "the original movie" names nothing.
            guard name.range(of: "^(?:movie|film|show|series)(?:\\s+(?:of|in|from)\\s.*)?$", options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
            let of = TitleLookup.splitKind(name)
            (title, kind, self.isOriginal) = (of?.rest ?? name, of?.kind, isOriginal)
            return
        }
        return nil
    }
}

/// "The Date Night playlist", "my playlist called Date Night" and "shuffle my Date Night playlist", taken apart.
struct PlaylistRequest: Equatable {
    /// Empty where only "my playlist" was said.
    let name: String
    let shuffled: Bool

    // English, and what Spanish, Portuguese, Italian, French and German say.
    private static let word = "(?:(?:video\\s+)?play\\s?list|lista de reproducci[oó]n|lista de reprodução|liste de lecture|wiedergabeliste)"
    private static let whose = "(?:(?:the|my|our|la mia|a minha|minha|mi|ma|la|die|meine)\\s+)?"
    private static let from = "(?:(?:something|anything|everything)\\s+(?:from|in|on)\\s+)?"
    private static let called = "(?:(?:called|named|titled|llamada|chamada|chiamata|appelée|namens)\\s+)?"
    private static let shuffle = "(?:shuffled|(?:on|in|with)\\s+shuffle|in\\s+(?:a\\s+)?random\\s+order|randomly)"

    init?(_ said: String) {
        var rest = said.trimmingCharacters(in: .whitespacesAndNewlines)
        let before = rest.count
        for pattern in ["^shuffle\\s+", "[\\s,]+\(Self.shuffle)$"] {
            rest = rest.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        let start = "^\(Self.from)\(Self.whose)"
        let parts = ["\(start)\(Self.word)()$", "\(start)(.+?)\\s+\(Self.word)$", "\(start)\(Self.word)\\s+\(Self.called)(.+)$"]
        for part in parts {
            guard let found = try? NSRegularExpression(pattern: part, options: .caseInsensitive)
                .firstMatch(in: rest, range: NSRange(rest.startIndex..., in: rest)), let name = Range(found.range(at: 1), in: rest) else { continue }
            self.name = String(rest[name])
            shuffled = rest.count < before
            return
        }
        return nil
    }
}

/// "Channel 7", "channel ABC" and "ABC channel", taken apart.
struct ChannelRequest: Equatable {
    /// A number or a name.
    let channel: String
    let isNumber: Bool

    init?(_ said: String) {
        let words = said.split(separator: " ").map(String.init).filter { !$0.isEmpty }
        let lower = words.map { $0.lowercased() }
        let from = lower.first == "the" ? 1 : 0
        guard words.count - from >= 2 else { return nil }
        let rest: [String]
        if lower[from] == "channel" {
            // "The Channel 5 channel".
            let end = lower.last == "channel" && words.count - from > 2 ? words.count - 1 : words.count
            rest = Array(words[min(end, from + (lower[from + 1] == "number" ? 2 : 1))..<end])
        } else if lower.last == "channel" {
            rest = Array(words[from..<(words.count - 1)])
        } else { return nil }
        guard !rest.isEmpty else { return nil }
        let name = rest.joined(separator: " ")
        let number = rest.count == 1 ? EpisodeRequest.words.firstIndex(of: name.lowercased()).map { String($0 + 1) } ?? name : name
        isNumber = number.range(of: "^\\d+([.-]\\d+)?$", options: .regularExpression) != nil
        channel = isNumber ? number : name
    }
}

extension ChannelRequest {
    /// "ABC live" and "ABC on live TV" without that; nil where it wasn't said. Saturday Night Live is a title first.
    static func withoutLive(_ said: String) -> String? {
        for pattern in ["\\s+(?:on\\s+)?live(?:\\s+tv)?$", "^(?:the\\s+)?live\\s+"] {
            let rest = said.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
            if rest != said, !rest.isEmpty { return rest }
        }
        return nil
    }
}

/// Finds titles on the signed-in server for Siri, as the page's Search does.
struct TitleLookup {
    enum Kind: String { case film = "Movie", show = "Series", channel = "TvChannel" }

    /// Siri gives up on more, which it takes in one at a time with their posters.
    static let most = 4

    let account: LibraryAccount
    /// What a name means first, before the server is searched.
    var known: KnownTitles?
    var load: (URLRequest) async throws -> Data = TitleLookup.fetch

    /// What was asked for by name: the titles called just that, else the server's first few.
    func titles(named said: String, of kinds: [Kind]) async throws -> [LibraryTitle] {
        Array(try await all(named: said, of: kinds).prefix(Self.most))
    }

    private func all(named said: String, of kinds: [Kind]) async throws -> [LibraryTitle] {
        let name = said.trimmingCharacters(in: .whitespacesAndNewlines)
        // As the page's Search, which asks for nothing shorter.
        guard name.count >= 2 else { return [] }
        var found = try await search(name, kinds)
        if Self.called(name, in: found).isEmpty { found = await otherwise(name, kinds) + found }
        // First, as "The Lego Movie", "The Truman Show" and "Blade Runner 2049" are called just that.
        let exact = Self.called(name, in: found)
        if !exact.isEmpty { return exact }
        // An episode's words, which `episodes(for:)` is for: whatever else the server finds isn't it.
        if let asked = EpisodeRequest(name) {
            // But for a film with an episode's number and no season's, as "Star Wars Episode 4".
            return asked.sure ? [] : Self.films(of: asked, in: found)
        }
        // "The Fargo movie", "the show Fargo".
        if let (rest, kind) = Self.splitKind(name) {
            let ofKind = kinds.contains(kind) ? try await all(named: rest, of: [kind]) : []
            if !ofKind.isEmpty || !kinds.contains(kind) { return ofKind }
        }
        // "Dune 1984".
        if let (rest, year) = Self.splitYear(name) {
            let named = try await all(named: rest, of: kinds)
            // Else a year off, as one a festival showed the year before it came out can be.
            for off in [[0], [-1, 1]] {
                let dated = named.filter { film in film.year.map { off.contains($0 - year) } ?? false }
                if !dated.isEmpty { return dated }
            }
            // A show with its year in its name: Doctor Who (2005).
            if kinds.contains(.show) {
                let shows = try await shows(dated: name)
                if !shows.isEmpty { return shows }
            }
        }
        let near = Self.near(name, in: found)
        // More than one is still a choice where none is near.
        return near.isEmpty && found.count > 1 ? found : near
    }

    /// Those with it for a subtitle: "Age of Ultron", "The Empire Strikes Back".
    private static func subtitled(_ name: String, in titles: [LibraryTitle]) -> [LibraryTitle] {
        let wanted = numbered(withoutThe(name))
        return wanted.isEmpty ? [] : titles.filter { title in
            let parts = title.name.replacingOccurrences(of: "\\s[-–—]\\s", with: ":", options: .regularExpression).split(separator: ":").map(String.init)
            return parts.indices.dropFirst().contains { numbered(withoutThe(parts[$0...].joined(separator: " ").trimmingCharacters(in: .whitespaces))) == wanted }
        }
    }

    /**
     * The server's guesses that can be what was said: with most of its words, and any number in it, so Zodiac isn't Zodiac
     * Killers nor John Wick John Wick 9. One with none of them, where it's the only guess, is listed by its original name.
     * Where the name is some title's subtitle, only those.
     */
    private static func near(_ name: String, in titles: [LibraryTitle]) -> [LibraryTitle] {
        let subtitled = subtitled(name, in: titles)
        if !subtitled.isEmpty { return subtitled }
        let wanted = Set(words(withoutThe(name)).map(digits))
        let near = titles.filter { title in
            let own = Set(words(title.name).map(digits)), shared = own.intersection(wanted)
            return shared.count * 2 > wanted.count && wanted.allSatisfy { Int($0) == nil || own.contains($0) }
        }
        if !near.isEmpty { return near }
        return titles.count == 1 && Set(words(titles[0].name).map(digits)).isDisjoint(with: wanted) ? titles : []
    }

    /// The films and shows with that name and no other, said with "the movie" or a year too.
    private func justCalled(_ name: String) async throws -> [LibraryTitle] {
        let found = Self.called(name, in: try await search(name, [.film, .show]))
        if !found.isEmpty { return found }
        if let (rest, kind) = Self.splitKind(name) { return Self.called(rest, in: try await search(rest, [kind])) }
        if let (rest, year) = Self.splitYear(name) {
            return Self.called(rest, in: try await search(rest, [.film, .show])).filter { $0.year == year }
        }
        return await otherwise(name, [.film, .show])
    }

    /// What is called that with the other ways to write a number, as HBO Two, Rocky 4 and Open Season Three are, or "and".
    private func otherwise(_ name: String, _ kinds: [Kind]) async -> [LibraryTitle] {
        var found: [LibraryTitle] = []
        for way in Self.ways(name) where found.isEmpty {
            // One of these failing is no more than one that finds nothing.
            found = Self.called(name, in: await (try? search(way, kinds)) ?? [])
        }
        return found
    }

    static func ways(_ name: String) -> [String] {
        let words = name.split(separator: " ").map(String.init)
        let written = { (as: (Int) -> String?) in
            words.enumerated().map { at, word in at == 0 ? word : Int(digits(word)).flatMap(`as`) ?? word }.joined(separator: " ")
        }
        let and = name.replacingOccurrences(of: "\\s+and\\s+", with: " & ", options: [.regularExpression, .caseInsensitive])
        let all = [written { String($0) }, written { $0 >= 1 && $0 <= EpisodeRequest.words.count ? EpisodeRequest.words[$0 - 1] : nil },
                   written { $0 >= 1 && $0 <= romans.count ? romans[$0 - 1].uppercased() : nil }, and]
        return all.enumerated().filter { $0.element.lowercased() != name.lowercased() && all.firstIndex(of: $0.element) == $0.offset }.map(\.element)
    }

    private static let romans = ["i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii"]

    /// A number in words or Roman numerals in digits; any other word as it is.
    static func digits(_ word: String) -> String {
        let word = word.lowercased()
        return (EpisodeRequest.words.firstIndex(of: word) ?? romans.firstIndex(of: word)).map { String($0 + 1) } ?? word
    }

    /// The film a number of an episode is, as in "Star Wars Episode 4", which its name has as IV.
    private static func films(of asked: EpisodeRequest, in found: [LibraryTitle]) -> [LibraryTitle] {
        guard asked.season == nil, case .number(let number) = asked.pick else { return [] }
        let show = plain(withoutThe(asked.show))
        return found.filter { film in
            guard !film.isShow, !film.isEpisode, plain(withoutThe(film.name)).hasPrefix(show) else { return false }
            let words = film.name.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
            guard let at = words.firstIndex(of: "episode"), at + 1 < words.count else { return false }
            return digits(words[at + 1]) == String(number)
        }
    }

    private func films(of asked: EpisodeRequest) async throws -> [LibraryTitle] {
        guard asked.season == nil, case .number = asked.pick else { return [] }
        return Self.films(of: asked, in: try await search("\(asked.show) Episode", [.film]))
    }

    /// The episode asked for, in each show called that.
    func episodes(for asked: EpisodeRequest) async throws -> [LibraryTitle] {
        var found: [LibraryTitle] = []
        // Where it may be a title instead, only of a show called just that.
        // A year says which of a name, whichever is being watched: Doctor Who 2005.
        var shows = try await self.shows(dated: asked.show)
        if shows.isEmpty { shows = try await known(named: asked.show, onlyShows: true) }
        let isLatest = asked.season == nil && asked.pick == .last(1)
        if shows.isEmpty {
            shows = try await self.shows(named: asked.show, exactly: !asked.sure)
            if !isLatest { shows = await bestKnownShow(asked.show, of: shows) }
        }
        // The last of several shows of a name is the newest's.
        if isLatest, let newest = shows.max(by: { ($0.year ?? 0) < ($1.year ?? 0) }) { shows = [newest] }
        for show in shows {
            if asked.season == nil, asked.pick == .next {
                if let next = try await episodeToPlay(ofShow: show.id) {
                    if !asked.unwatched || !next.watched { found.append(next) }
                } else if !asked.unwatched { found.append(show) }
                continue
            }
            var season: Int?
            if case .number(let number) = asked.season { season = number }
            let all = try await episodes(ofShow: show.id, season: season)
            if let one = Self.episode(asked, of: all) { found.append(one) }
        }
        return found
    }

    /// Without the specials.
    private static func inOrder(_ all: [LibraryTitle]) -> [LibraryTitle] {
        all.filter { ($0.season ?? 1) > 0 }.enumerated()
            .sorted { ($0.element.season ?? 1, $0.element.episode ?? 0, $0.offset) < ($1.element.season ?? 1, $1.element.episode ?? 0, $1.offset) }
            .map(\.element)
    }

    /// What has aired of these, and whether one has a date to come.
    private static func aired(_ all: [LibraryTitle], now: Date) -> (episodes: [LibraryTitle], isMore: Bool) {
        var aired = all.filter { $0.airs.map { $0 <= now } ?? true }
        // One without a date after those that have theirs is yet to come.
        if aired.contains(where: { $0.airs != nil }) { while aired.last.map({ $0.airs == nil }) == true { aired.removeLast() } }
        return (aired, all.contains { $0.airs.map { $0 > now } ?? false })
    }

    /// The one asked for among the season's episodes, or the show's where the season has no number.
    static func episode(_ asked: EpisodeRequest, of all: [LibraryTitle], now: Date = Date()) -> LibraryTitle? {
        var pool = all
        if case .number = asked.season {} else { pool = Self.inOrder(all) }
        var aired = Self.aired(pool, now: now).episodes
        if asked.season == .last {
            let last = aired.compactMap(\.season).max()
            aired = aired.filter { $0.season == last }
            pool = pool.filter { $0.season == last }
        }
        if asked.unwatched { aired = aired.filter { !$0.watched } }
        switch asked.pick {
        case .number(let number):
            // Without a season it counts through the show, unless the show has the number itself, as one that never starts again does.
            if asked.season == nil, Set(pool.map(\.season)).count > 1 {
                let own = pool.filter { $0.episode == number }
                let goesOn = pool.first { ($0.season ?? 1) > 1 }.map { ($0.episode ?? 1) > 1 } ?? false
                if goesOn { return own.first }
                return pool.indices.contains(number - 1) ? pool[number - 1] : nil
            }
            if let one = pool.first(where: { $0.episode == number }) { return one }
            // A season whose numbers go on from the one before: its fifth is the fifth in it.
            return (pool.first?.episode ?? 1) > number && pool.indices.contains(number - 1) ? pool[number - 1] : nil
        case .last(let back): return aired.count >= back ? aired[aired.count - back] : nil
        case .random: return aired.randomElement()
        case .next: return next(in: aired)
        case .watched: return aired.last(where: \.watched)
        case .named(let name):
            let wanted = plain(withoutThe(name))
            return pool.first { plain(withoutThe($0.name)) == wanted } ?? pool.first { !wanted.isEmpty && plain($0.name).contains(wanted) }
        }
    }

    /// The shows called that, or the server's first where none is; "Smallville's season 2" is Smallville's too.
    func shows(named name: String, exactly: Bool = false) async throws -> [LibraryTitle] {
        let found = try await titles(named: name, of: [.show])
        let exact = Self.called(name, in: found)
        if !exact.isEmpty { return exact }
        if let (rest, kind) = Self.splitKind(name), kind == .show { return try await shows(named: rest, exactly: exactly) }
        // "The Smallville season 2 finale" isn't of a show called that.
        if found.isEmpty, name.lowercased().hasPrefix("the ") { return try await shows(named: Self.withoutThe(name), exactly: exactly) }
        for end in ["'s", "’s"] where name.lowercased().hasSuffix(end) {
            return try await shows(named: String(name.dropLast(2)), exactly: exactly)
        }
        // Its first guess that's near: Star Wars isn't Star Trek.
        return exactly ? [] : Array(Self.near(name, in: found).prefix(1))
    }

    /// Those of one season, or all.
    func episodes(ofShow id: String, season: Int?) async throws -> [LibraryTitle] {
        let all = try await items("/Shows/\(Self.encoded(id))/Episodes", season.map { ["Season": String($0)] } ?? [:], within: 20)
        return season == nil ? all : all.filter { $0.season == nil || $0.season == season }
    }

    /// The first one not watched, else the first.
    static func next(in season: [LibraryTitle]) -> LibraryTitle? {
        season.first { !$0.watched } ?? season.first
    }

    /**
     * Everything that what was said can mean, a few at most: a film, a show, an episode or a live channel. A name several
     * films have is the first of their series, where they are one: Scream is 1996's, and Avengers 2012's.
     */
    func matches(for said: String) async throws -> [LibraryTitle] {
        let name = said.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let asked = PlaylistRequest(name) else { return try await titlesOrChannels(for: name) }
        // A title can have the word, as The Playlist does, which is asked for as one's own playlists are.
        async let title = try? justCalled(name)
        let lists = Self.playlists(named: asked.name, in: await playlists())
        let called = await title ?? []
        if !called.isEmpty, asked.name.isEmpty || !lists.exact { return Array(called.prefix(Self.most)) }
        if lists.found.count > Self.most { return [Self.allPlaylists].compactMap { $0 } }
        if !lists.found.isEmpty { return lists.found.map { $0.playlist(shuffled: asked.shuffled) } }
        // "The Playlist season 1" and "the Playlist show"; else only a title with all that was said, as "Infinite Playlist" has.
        if EpisodeRequest(name) != nil || Self.splitKind(name) != nil || ChannelRequest(name) != nil {
            return try await titlesOrChannels(for: name)
        }
        let wanted = Set(Self.words(Self.withoutThe(name)))
        return Array(try await all(named: name, of: [.film, .show]).filter { wanted.isSubset(of: Self.words($0.name)) }.prefix(Self.most))
    }

    /// None from a server without any.
    private func playlists() async -> [LibraryTitle] {
        ((try? await items("/Items", ["Recursive": "true", "IncludeItemTypes": "Playlist", "SortBy": "SortName"])) ?? []).filter(\.isPlaylist)
    }

    /// Those called that, else those near it; all where no name was said.
    static func playlists(named said: String, in all: [LibraryTitle]) -> (found: [LibraryTitle], exact: Bool) {
        if said.isEmpty { return (all, false) }
        // Without "my" and "playlist", which either can have: "my favorites playlist" for My Favorites, or Favorites Playlist.
        let bare = { (name: String) in
            let words = words(name).map(digits), rest = words.filter { !["the", "my", "playlist"].contains($0) }
            return rest.isEmpty ? words : rest
        }
        let wanted = bare(said)
        let exact = all.filter { bare($0.name) == wanted || bare($0.name).joined() == wanted.joined() }
        // Of two called My Movies and The Movies, the one called just what was said.
        if exact.count > 1, let one = exact.first(where: { plain($0.name) == plain(said) }) { return ([one], true) }
        if !exact.isEmpty || wanted.isEmpty { return (exact, true) }
        let near = all.filter { one in
            let own = Set(bare(one.name)), asked = Set(wanted)
            return !own.isEmpty && (own.isSubset(of: asked) || own.intersection(asked).count * 2 > asked.count)
        }
        return (near, false)
    }

    /// What stands for the list of them, for the app to open.
    static let allPlaylists = LibraryTitle(["Id": playlistId("", shuffled: false, name: "Playlists"), "Name": "Playlists", "Type": "Playlist"], server: "")

    static func playlistId(_ id: String, shuffled: Bool, name: String) -> String { "playlist|\(id)|\(shuffled ? 1 : 0)|\(name)" }

    /// A playlist's name from such an id; nil for a title's.
    static func playlistName(id: String) -> String? {
        let parts = id.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false)
        return parts.count == 4 && parts[0] == "playlist" ? String(parts[3]) : nil
    }

    private func titlesOrChannels(for name: String) async throws -> [LibraryTitle] {
        if Self.isNoName(name) { return Array(Self.called(name, in: try await search(name, [.film, .show])).prefix(Self.most)) }
        // A title called just that comes first, so "Open Season 2" isn't a season's.
        let mine = try await known(named: name)
        if !mine.isEmpty { return mine }
        if let asked = EpisodeRequest(name) {
            // A title or a channel can have those words: Open Season 2, Test Pilot, Sky Cinema Premiere.
            async let title = try? justCalled(name)
            async let live = asked.sure ? nil : try? channels(named: name)
            async let episodes = episodes(for: asked)
            let called = await title ?? []
            if !called.isEmpty { return Array(called.prefix(Self.most)) }
            if let live = await live, live.surety != .near { return [live.channel] }
            let found = try await episodes
            return Array((found.isEmpty ? try await films(of: asked) : found).prefix(Self.most))
        }
        if let asked = VersionRequest(name) {
            // A title can have the word: Jay and Silent Bob Reboot, The Original Kings of Comedy.
            async let title = try? justCalled(name)
            let versions = try await versions(for: asked)
            if let called = await title, !called.isEmpty { return Array(called.prefix(Self.most)) }
            // One with none of its name is a series': the original Harry Potter movie.
            if !versions.isEmpty || !asked.isOriginal { return versions }
            if asked.kind != .show { return try await self.films(for: SequelRequest(series: asked.title, pick: .number(1)), said: asked.title) }
            return []
        }
        if let asked = SequelRequest(name) {
            let found = try await films(for: asked, said: name)
            if !found.isEmpty { return Array(found.prefix(Self.most)) }
            // Nor is it whatever else the server finds.
            return Array(Self.called(name, in: try await all(named: name, of: [.film, .show])).prefix(Self.most))
        }
        if let asked = SequelRequest(bare: name), ChannelRequest(name) == nil {
            // First what has the words in its name: New Girl, The Last of Us, Star Wars: The Last Jedi.
            let words = Self.words(Self.withoutThe(name))
            let has = { (title: LibraryTitle) in
                let all = Self.words(title.name)
                return all.count >= words.count && (0...(all.count - words.count)).contains { Array(all[$0..<($0 + words.count)]) == words }
            }
            if try await !search(name, [.film, .show]).contains(where: has) {
                let versions = try await versions(bare: asked)
                if !versions.isEmpty { return Array(versions.prefix(Self.most)) }
            }
        }
        // At once, so a channel list doesn't hold a film up; and a server without one, or a slow one, only has none.
        async let live = try? channels(named: name)
        var named = try await all(named: name, of: [.film, .show])
        let tuned = await live
        var channel = tuned?.channel
        let sure = tuned?.surety == .asked
        var exact = Self.called(name, in: named)
        // The better known of a film and a show of the name, but for what's too new for the list to know.
        if let better = Self.betterKnown(name, of: exact) {
            named = better
            exact = better
        }
        if exact.contains(where: \.isShow) {
            exact = await bestKnownShow(name, of: exact)
            named = exact
        } else if exact.isEmpty, let (rest, kind) = Self.splitKind(name), kind == .show {
            named = await bestKnownShow(rest, of: named)
        }
        // One that plays a title round the clock, as lists have for many, isn't what the title's name asks for, nor one whose name only starts with it.
        if !sure, !exact.isEmpty, let found = channel, Self.isLoop(found) || tuned?.surety == .near { channel = nil }
        if channel == nil || !sure && !Self.isNetwork(name) && (!exact.isEmpty || tuned?.surety == .near) {
            let kind = Self.splitKind(name)
            let series = exact.isEmpty && kind?.kind == .film ? kind?.rest ?? name : name
            let called = Self.called(series, in: named)
            // A show of that name doesn't matter where the films are surely a series, as Scream's. Else it and the film are a choice,
            // however many others have the name: Hannibal of 2001 or the show, for all there's one of 1959.
            // Nor one where no film has the name, as Harry Potter's, unless it's out and none of the films is being watched.
            let shows = called.filter { $0.isShow && Self.isOut($0) }
            // One whose name the first film's goes on from, as Percy Jackson and the Olympians, is as likely meant.
            let isShows = { (film: LibraryTitle) in
                kind == nil && named.contains { $0.isShow && Self.isOut($0) && Self.words(film.name).starts(with: Self.words($0.name)) }
            }
            if called.contains(where: { !$0.isShow }) || (kind == nil || kind?.kind == .film) && Self.splitYear(name) == nil,
                let film = try await film(ofSeries: series, called: called),
                film.watching || (shows.isEmpty && !isShows(film.title)) || called.contains(where: { !$0.isShow }) {
                if film.watching || film.sure || shows.isEmpty { return [film.title] }
                return Array(([film.title] + shows).prefix(Self.most))
            }
        }
        if channel == nil, exact.isEmpty, let asked = SequelRequest(numbered: name) {
            if let series = FilmSeries.named(asked.series) {
                if series.isNumbered, let one = await listed(for: asked) { return [one] }
                if !series.isNumbered, case .number(let number) = asked.pick, let episode = EpisodeRequest("\(asked.series) episode \(number)") {
                    return try await films(of: episode)
                }
            }
            let films = try await search(asked.series, [.film])
            let film = Self.sequels(of: asked.series, pick: asked.pick, in: films)
            // Rocky 1 is the first Rocky, but Rogue One isn't the first Rogue.
            if !film.isEmpty, asked.pick != .number(1) || Self.isSeries(asked.series, in: films) { return film }
        }
        guard let channel else {
            // A channel that isn't there isn't whatever else the server finds, but may be a title: Channel Zero.
            return Array((ChannelRequest(name) == nil ? named : exact).prefix(Self.most))
        }
        // "Channel 7", and a network's name: films are called ABC and Fox too, though not many ask for those.
        if sure || exact.isEmpty || Self.isNetwork(name) { return [channel] }
        return Array((exact + [channel]).prefix(Self.most))
    }

    /// The shows or the films of these where `BetterKnown` has the name. Nil where they're all of a kind, or one of the others is of
    /// the last two years; and for a series called what its first film is, which is that.
    private static func betterKnown(_ name: String, of titles: [LibraryTitle]) -> [LibraryTitle]? {
        let isShow = BetterKnown.isShow(name)
        guard isShow || BetterKnown.isFilm(name), FilmSeries.alone(name)?.isNamed(name) != true else { return nil }
        let better = titles.filter { $0.isShow == isShow }, others = titles.filter { $0.isShow != isShow }
        let new = Calendar(identifier: .gregorian).component(.year, from: Date()) - 2
        return better.isEmpty || others.isEmpty || others.contains { ($0.year ?? 0) >= new } ? nil : better
    }

    /**
     * What's called that in the first list that has any: Continue Watching and Next Up, the downloads, Upcoming, the favourites. Said
     * with "the movie", "the show" or a year, only what those fit. Empty where the server is to be searched.
     */
    private func known(named name: String, onlyShows: Bool = false) async throws -> [LibraryTitle] {
        guard let known, known.server == account.server else { return [] }
        var ways: [(name: String, kind: Kind?, year: Int?)] = [(name, nil, nil)]
        if let (rest, year) = Self.splitYear(name) { ways.append((rest, nil, year)) }
        if let (rest, kind) = Self.splitKind(name) {
            ways.append((rest, kind, nil))
            if let (rest, year) = Self.splitYear(rest) { ways.append((rest, kind, year)) }
        }
        for end in ["'s", "’s"] where onlyShows && name.lowercased().hasSuffix(end) { ways.append((String(name.dropLast(2)), nil, nil)) }
        for (at, list) in [known.watching, known.downloads, known.upcoming, known.favourites].enumerated() {
            for way in ways {
                let fit = list.filter { one in
                    (!onlyShows || one.isShow) && (way.kind == nil || one.isShow == (way.kind == .show)) && (way.year == nil || one.year == way.year)
                }
                var found = Self.called(way.name, among: fit, \.name), isSequel = false
                // The last watched of them; and of a series' films, the first.
                if at == 0 { found = Array(found.prefix(1)) }
                if !found.contains(where: \.isShow), let first = found.min(by: { $0.year ?? .max < $1.year ?? .max }) { found = [first] }
                // Or a later one of the series being watched: Rocky III for Rocky, but for one of a year.
                if at == 0, found.isEmpty, way.kind != .show, way.year == nil, let sequel = fit.first(where: { one in
                    guard !one.isShow else { return false }
                    if let series = FilmSeries.named(way.name) { return series.has(one.name, year: one.year) }
                    return switch Self.part(of: one.name, in: way.name) { case .number, .subtitle: true; default: false }
                }) { (found, isSequel) = ([sequel], true) }
                // None where the server no longer has them.
                var titles = found.isEmpty ? [] : try await titles(ids: found.prefix(Self.most).map(\.id))
                // Nor a making-of for its series' name.
                if isSequel { titles.removeAll(where: \.isExtra) }
                if !titles.isEmpty { return titles }
            }
        }
        return []
    }

    /// Which list what was found is in, for the log.
    func list(of found: [LibraryTitle]) -> String? {
        guard let known, known.server == account.server, let id = found.first.map({ $0.showId ?? $0.id }) else { return nil }
        return [("what's being watched", known.watching), ("the downloads", known.downloads), ("Upcoming", known.upcoming), ("the favourites", known.favourites)]
            .first { $0.1.contains { $0.id == id } }?.0
    }

    /// These titles with only the best known of the shows of that name, where one clearly is: The Office of 2005. All where another
    /// is of the last two years, which the list may not know.
    private func bestKnownShow(_ name: String, of titles: [LibraryTitle]) async -> [LibraryTitle] {
        guard let year = BetterKnown.showYear(of: name), let first = titles.firstIndex(where: \.isShow) else { return titles }
        var shows = titles.filter(\.isShow)
        // A server can have it under a name of its own: The Office (US).
        if !shows.contains(where: { $0.year == year }) { shows = (try? await all(called: name, of: [.show])) ?? [] }
        let new = Calendar(identifier: .gregorian).component(.year, from: Date()) - 2
        guard let best = shows.first(where: { $0.year == year }) ?? shows.first(where: { abs(($0.year ?? 0) - year) == 1 }),
              !shows.contains(where: { $0.id != best.id && ($0.year ?? 0) >= new }) else { return titles }
        return titles[..<first].filter { !$0.isShow } + [best] + titles[first...].filter { !$0.isShow }
    }

    /// The shows of a name from the year said with it, else from one beside it; none where there's a show called all that.
    private func shows(dated said: String) async throws -> [LibraryTitle] {
        guard let (title, year) = Self.splitYear(Self.splitKind(said).flatMap { $0.kind == .show ? $0.rest : nil } ?? said),
              Self.called(said, in: try await search(said, [.show])).isEmpty else { return [] }
        let shows = try await all(called: title, of: [.show])
        let exact = shows.filter { $0.year == year }
        return exact.isEmpty ? shows.filter { abs(($0.year ?? 0) - year) == 1 } : exact
    }

    /// The titles of a name, the oldest first. Servers tell shows apart in it: The Office (US), Battlestar Galactica (2003).
    private func all(called title: String, of kinds: [Kind]) async throws -> [LibraryTitle] {
        let bare = { (name: String) in
            Self.plain(Self.withoutThe(name.replacingOccurrences(of: "\\s*\\((?:\\d{4}|[A-Z]{2})\\)$", with: "", options: .regularExpression)))
        }
        let wanted = bare(title)
        return try await search(title, kinds)
            .filter { bare($0.name) == wanted && $0.year != nil && Self.isOut($0) && !$0.isExtra }
            .sorted { ($0.year ?? 0) < ($1.year ?? 0) }
    }

    /**
     * "The newest Doctor Who" is the last episode of the show watched, else of the newest of the name, and "the newest Doctor Who
     * show" that show. "The latest Scream" is a film, as a series of films is; where there's a show as well it's a choice, but
     * for a series `FilmSeries` has. Empty where neither is called that, as in "New York".
     */
    private func versions(bare asked: SequelRequest) async throws -> [LibraryTitle] {
        let split = Self.splitKind(asked.series), title = split?.kind == .show ? split?.rest ?? asked.series : asked.series
        let isShow = split?.kind == .show
        let series = isShow ? nil : FilmSeries.named(title)
        let ofSeries = series == nil ? nil : await listed(for: asked)
        if let ofSeries, series?.isNamed(title) == true { return [ofSeries] }
        let dated = try await self.shows(dated: title)
        let shows = dated.isEmpty ? try await all(called: title, of: [.show]) : dated
        let watching = known?.server == account.server ? known?.watching.filter(\.isShow).map(\.id) ?? [] : []
        let show: LibraryTitle? = switch asked.pick {
        case .last(let back) where isShow: shows.dropLast(back - 1).last
        case .number(let number): shows.indices.contains(number - 1) && (isShow || shows.count > 1) ? shows[number - 1] : nil
        default: shows.first { watching.contains($0.id) } ?? shows.last
        }
        if isShow { return show.map { [$0] } ?? [] }
        var found: [LibraryTitle] = []
        if let show {
            let words: String? = switch asked.pick {
            case .last(let back): back == 1 ? "the last episode of" : back == 2 ? "the second to last episode of" : nil
            case .random: "a random episode of"
            default: nil
            }
            if let words, let episode = EpisodeRequest("\(words) \(title)") {
                found = Self.episode(episode, of: try await episodes(ofShow: show.id, season: nil)).map { [$0] } ?? [show]
            } else { found = [show] }
            if watching.contains(show.id) { return found }
        }
        if let ofSeries { return found + [ofSeries] }
        let films = try await films(ofSeries: title)
        // With a show, "Name: Something" is one of its specials, as Doctor Who's are listed as films; only a number makes a series.
        let isNumbered = films.contains { if case .number = Self.part(of: $0.name, in: title) { true } else { false } }
        guard shows.isEmpty ? Self.isSeries(title, in: films) || !Self.called(title, in: films).isEmpty : isNumbered else { return found }
        return await found + sequels(for: SequelRequest(series: title, pick: asked.pick), in: films)
    }

    /**
     * The first made of a name, or those made since. The oldest show is the original, but the oldest film can be a stranger, as
     * the Scream of 1981 is, so it's the original only where it's a series' first too, or the only one; else they're a choice.
     */
    private func versions(for asked: VersionRequest) async throws -> [LibraryTitle] {
        if !asked.isOriginal {
            // Those under a new name, which the servers' titles don't tell: the Spider-Man reboot.
            var again: [LibraryTitle] = []
            for kind in [Kind.film, .show] where asked.kind == nil || asked.kind == kind {
                for one in FilmSeries.reboots(of: asked.title, shows: kind == .show) {
                    if let title = await listed(one, kind) { again.append(title) }
                }
            }
            if !again.isEmpty { return Array(again.prefix(Self.most)) }
        }
        let found = try await all(called: asked.title, of: asked.kind.map { [$0] } ?? [.film, .show])
        let films = found.filter { !$0.isShow }, shows = found.filter(\.isShow)
        guard asked.isOriginal else {
            var again = (films.dropFirst() + shows.dropFirst()).sorted { ($0.year ?? 0) < ($1.year ?? 0) }
            // Of several films, the newest where a numbered one goes on from it: Dune of 2021, whatever else has the name. Not
            // Cinderella of 1950, which others came after.
            if films.count > 2, shows.count < 2 {
                let series = try await self.films(ofSeries: asked.title)
                if series.contains(where: { Self.part(of: $0.name, in: asked.title) == .number(2) }),
                   let start = Self.order(of: asked.title, in: series).first, again.last?.id == start.id { return [start] }
            }
            // A show made of a film, or a film of a show: the Fargo reboot.
            if again.isEmpty, let first = found.first { again = found.filter { $0.year != first.year } }
            return Array(again.suffix(Self.most))
        }
        var original = films
        if films.count > 1, let start = FilmSeries.alone(asked.title)?.films.first, let one = start.first(of: films) {
            original = [one]
        } else if films.count > 1, films[0].year == BetterKnown.year(of: asked.title) {
            original = [films[0]]
        } else if films.count > 1 {
            let series = try await self.films(ofSeries: asked.title)
            if Self.isSeries(asked.title, in: series), Self.order(of: asked.title, in: series).first?.id == films[0].id { original = [films[0]] }
        }
        return Array((shows.prefix(1) + original).prefix(Self.most))
    }

    /// The film asked for in a series. More than one where it isn't sure, for the person to pick.
    private func films(for asked: SequelRequest, said: String) async throws -> [LibraryTitle] {
        // "The Last Starfighter movie" is a film called that, and "the first Purge movie" may be The First Purge.
        if let one = await listed(for: asked) {
            guard asked.pick == .number(1), let (rest, _) = Self.splitKind(said) else { return [one] }
            return [one] + Self.called(rest, in: (try? await search(rest, [.film])) ?? []).filter { $0.id != one.id }
        }
        let found = try await films(ofSeries: asked.series)
        let one = await sequels(for: asked, in: found)
        guard let (rest, _) = Self.splitKind(said) else { return one }
        let named = Self.called(rest, in: found.isEmpty ? try await search(rest, [.film]) : found)
        if asked.pick != .number(1), !named.isEmpty { return named }
        return one + named.filter { film in !one.contains { $0.id == film.id } }
    }

    /// The one asked for in a series `FilmSeries` has. Nil where it hasn't, or the server gives none by that name, as in another language.
    private func listed(for asked: SequelRequest) async -> LibraryTitle? {
        guard let series = FilmSeries.named(asked.series) else { return nil }
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        let films = series.films.filter { $0.year <= year }
        switch asked.pick {
        case .number(let number):
            return films.indices.contains(number - 1) ? await listed(films[number - 1]) : nil
        case .last(let back):
            async let named = back == 1 ? try? self.films(ofSeries: asked.series) : nil
            var last: LibraryTitle?
            // The one before where the server hasn't got it, or it isn't out.
            for film in films.dropLast(back - 1).suffix(back == 1 ? 3 : 1).reversed() where last == nil { last = await listed(film) }
            // One since the list was written.
            guard let last, let found = await named, let newer = await sequels(for: asked, in: found).first,
                  (newer.year ?? 0) > max(last.year ?? 0, films.last?.year ?? 0) else { return last }
            return switch Self.part(of: newer.name, in: asked.series) { case .number, .subtitle: newer; default: last }
        case .random:
            for film in films.shuffled().prefix(3) { if let one = await listed(film) { return one } }
            return nil
        case .next:
            var first: LibraryTitle?
            for film in films {
                guard let one = await listed(film) else { continue }
                if !one.watched { return one }
                first = first ?? one
            }
            return first
        }
    }

    /// A film of the list, on the server: called that, else with more to its name, as "Episode V" of Star Wars.
    private func listed(_ film: FilmSeries.Film, _ kind: Kind = .film) async -> LibraryTitle? {
        var longer: LibraryTitle?
        for name in film.names {
            let found = ((try? await search(name, [kind])) ?? []).filter { film.isYear($0.year) && Self.isOut($0) && !$0.isExtra }
            if let one = film.first(of: Self.called(name, in: found)) { return one }
            // Not of two words, which others can have: the Star Wars Holiday Special.
            let wanted = Set(Self.words(Self.withoutThe(name)))
            if wanted.count > 2, longer == nil { longer = found.filter { wanted.isSubset(of: Self.words($0.name)) }.min { $0.name.count < $1.name.count } }
        }
        return longer
    }

    /// As `Self.sequels`, but for one that turns out to be an extra.
    private func sequels(for asked: SequelRequest, in found: [LibraryTitle]) async -> [LibraryTitle] {
        let one = Self.sequels(of: asked.series, pick: asked.pick, in: found)
        guard one.count == 1, let all = await described(found, ofSeries: asked.series, for: one[0]) else { return one }
        return Self.sequels(of: asked.series, pick: asked.pick, in: all)
    }

    /// The films with their genres and lengths, where this one turns out to be an extra, else nil. Not every search gives the
    /// genres, and few how long a film is, so the server is asked for it alone, and for the others only where it is one.
    private func described(_ found: [LibraryTitle], ofSeries series: String, for film: LibraryTitle) async -> [LibraryTitle]? {
        let isUnsure = { (film: LibraryTitle) in
            guard !film.isShow, !film.isExtra, film.genres.isEmpty || film.runtime == nil else { return false }
            return switch Self.part(of: film.name, in: series) { case .subtitle, .and, .words: true; default: false }
        }
        guard isUnsure(film), let full = await details(of: [film]).first, full.isExtra else { return nil }
        let others = await details(of: found.filter { isUnsure($0) && $0.id != film.id })
        return found.map { film in ([full] + others).first { $0.id == film.id }.map(film.described) ?? film }
    }

    /// None where the server is slow or fails, as Siri waits.
    private func details(of films: [LibraryTitle]) async -> [LibraryTitle] {
        guard !films.isEmpty else { return [] }
        return (try? await items("/Items", ["Ids": films.map(\.id).joined(separator: ","), "Fields": Self.fields], within: 4)) ?? []
    }

    private func films(ofSeries series: String) async throws -> [LibraryTitle] {
        // Without "The", which the sequels' names may not have: Avengers: Endgame.
        let series = Self.withoutThe(series)
        var found = try await search(series, [.film])
        if !Self.isSeries(series, in: found), let and = Self.ways(series).first(where: { $0.contains("&") }) {
            found += try await search(and, [.film]).filter { film in !found.contains { $0.id == film.id } }
        }
        // What tells the first film from others of its name, where a full page left it out.
        if found.contains(where: { Self.part(of: $0.name, in: series) == .number(2) }) { return found }
        let second = try await search("\(series) 2", [.film]).filter { film in !found.contains { $0.id == film.id } }
        return found + second
    }

    /// Whether there's more than films of the name alone, which can be remakes or strangers.
    private static func isSeries(_ series: String, in found: [LibraryTitle]) -> Bool {
        let parts = withoutExtras(series, found).filter { !$0.isShow }.compactMap { part(of: $0.name, in: series) }
        return parts.filter { $0 == .and }.count > 2 || parts.contains { switch $0 { case .number, .subtitle: true; default: false } }
    }

    /// Without documentaries and shorts, unless most of the series are, as Jackass's and Wallace & Gromit's. One with a number is
    /// the series' own.
    private static func withoutExtras(_ series: String, _ found: [LibraryTitle]) -> [LibraryTitle] {
        let films = found.filter { !$0.isShow && part(of: $0.name, in: series) != nil }
        let extras = films.filter { film in
            if case .number = part(of: film.name, in: series) { return false }
            return film.isExtra
        }.map(\.id)
        return extras.count * 2 > films.count ? found : found.filter { !extras.contains($0.id) }
    }

    /// Films of one name in the server's order, but for the one that's clearly the best known: Aladdin of 1992, not of 2019. One
    /// from the last two years that the server has first stays so.
    private static func bestKnownFirst(_ films: [LibraryTitle], of name: String) -> [LibraryTitle] {
        guard films.count > 1, let year = BetterKnown.year(of: name),
              (films[0].year ?? 0) < Calendar(identifier: .gregorian).component(.year, from: Date()) - 2,
              let at = films.firstIndex(where: { $0.year == year }) ?? films.firstIndex(where: { abs(($0.year ?? 0) - year) == 1 }) else { return films }
        return [films[at]] + films[..<at] + films[(at + 1)...]
    }

    /**
     * The film a series' name alone means: the one being watched, else its first. Nil where the name isn't a series', or
     * where a later film is called just that and the first isn't, as Barbie and Fast & Furious are. Sure where a number or
     * `FilmSeries` says it's a series.
     */
    private func film(ofSeries series: String, called exact: [LibraryTitle]) async throws -> (title: LibraryTitle, watching: Bool, sure: Bool)? {
        let alone = Self.bestKnownFirst(exact.filter { !$0.isShow }, of: series)
        let isNew = alone.first.map { ($0.year ?? 0) >= Calendar(identifier: .gregorian).component(.year, from: Date()) - 2 && Self.isOut($0) } ?? false
        // One being watched is `known(named:)`'s.
        if let listed = FilmSeries.alone(series), let start = listed.films.first, !(alone.count > 1 && isNew) {
            // Rambo is a film of the series itself; the Captain America of 1944 isn't.
            let own = alone.filter { listed.has($0.name, year: $0.year) }
            if let one = start.first(of: own) ?? own.first { return (one, false, listed.isNamed(series)) }
            if let one = await self.listed(start) { return (one, false, alone.isEmpty || listed.isNamed(series)) }
        }
        let found = try await films(ofSeries: series)
        let (films, first, unsure) = Self.order(of: series, in: found)
        // Of several called just that, the server's first is the one most mean.
        guard Self.isSeries(series, in: found), unsure.isEmpty else { return alone.count > 1 ? (alone[0], false, false) : nil }
        let watching = known?.server == account.server ? known?.watching ?? [] : []
        let isWatched = { (film: LibraryTitle) in
            watching.contains { !$0.isShow && (film.id == $0.id || film.year == $0.year && Self.plain(film.name) == Self.plain($0.name)) }
        }
        // Strangers can share a name, and so can the "Name: Something" of others, as Obsession's do: only a numbered film says which
        // of them is meant, as Scream 2 does, and not of one too new for sequels. Else it's the server's first.
        let numbered = films.contains { if case .number = $0.part { true } else { false } }
        if alone.count > 1, Self.isOut(alone[0]), !films.contains(where: { isWatched($0.film) }) {
            if isNew || !numbered { return (alone[0], false, numbered) }
        }
        guard let start = first ?? films.first?.film else { return nil }
        if !alone.contains(where: { $0.id == start.id }), alone.contains(where: { ($0.year ?? 0) >= (start.year ?? 0) }) { return nil }
        // A lone "Name: Something" doesn't make a series of a name no film has.
        if alone.isEmpty, films.count < 2 { return nil }
        for one in watching where !one.isShow {
            if let film = films.first(where: { $0.film.id == one.id || $0.film.year == one.year && Self.plain($0.film.name) == Self.plain(one.name) }) {
                if let all = await described(found, ofSeries: series, for: film.film),
                   !Self.withoutExtras(series, all).contains(where: { $0.id == film.film.id }) { continue }
                return (film.film, true, true)
            }
        }
        return (start, false, numbered)
    }

    /// "A random movie" and "the last episode", which name nothing.
    private static func isNoName(_ said: String) -> Bool {
        said.range(of: "^(?:(?:the|an?|any|some|my)\\s+)?(?:(?:random|last|latest|newest|new|next|first|final)\\s+)?(?:movie|film|show|series|season|episode)$",
                   options: [.regularExpression, .caseInsensitive]) != nil
    }

    /**
     * The films of a series, by name and year, as the servers don't say which are: a film has the series' name, alone, with a
     * number or with a subtitle. Of those with the name alone, as Scream is from 1981, 1996 and 2022, the first is the one the
     * server gives first of those before the second film.
     */
    static func sequels(of series: String, pick: SequelRequest.Pick, in found: [LibraryTitle], today: Date = Date()) -> [LibraryTitle] {
        let (films, first, unsure) = order(of: series, in: found, today: today)
        if pick == .number(1), !unsure.isEmpty { return unsure }
        let one: LibraryTitle? = switch pick {
        case .number(1): first ?? films.first?.film
        case .number(let number):
            films.first { $0.part == .number(number) }?.film ?? (films.count >= number && number > 0 ? films[number - 1].film : nil)
        case .last(let back): films.count >= back ? films[films.count - back].film : nil
        case .random: films.randomElement()?.film
        case .next: (films.first { !$0.film.watched } ?? films.first)?.film
        }
        return one.map { [$0] } ?? []
    }

    /// Whether it's come out: from its year, where its day isn't known.
    private static func isOut(_ title: LibraryTitle, today: Date = Date()) -> Bool {
        title.released.map { $0 <= today } ?? title.year.map { $0 <= Calendar(identifier: .gregorian).component(.year, from: today) } ?? true
    }

    /**
     * A series' films in order, the first by its name alone, and those it could be where nothing tells. Not those yet to come
     * out.
     */
    private static func order(
        of series: String, in found: [LibraryTitle], today: Date = Date()
    ) -> (films: [(film: LibraryTitle, part: SeriesPart)], first: LibraryTitle?, unsure: [LibraryTitle]) {
        let films = withoutExtras(series, found).compactMap { film in
            film.isShow || film.year == nil ? nil : part(of: film.name, in: series).map { (film: film, part: $0, year: film.year ?? 0) }
        }.filter { isOut($0.film, today: today) }
        let alone = films.filter { $0.part == .alone }
        let second = films.filter { $0.part == .number(2) }.map(\.year).min()
        // Where films have numbers or subtitles, one with other words after the name is another film: Scream Queen, Avengers
        // Grimm. Where they go on with "and", so is one with a subtitle: Harry Potter: A History of Magic.
        let goesOn = films.filter { $0.part == .and }.count > 2
        let marked = goesOn || films.contains { switch $0.part { case .number, .subtitle: true; default: false } }
        // But where no film has the name alone, one with "and" within ten years before those is their first: Percy Jackson & the
        // Olympians: The Lightning Thief, Fantastic Beasts and Where to Find Them.
        let sequel = films.filter { switch $0.part { case .number, .subtitle: true; default: false } }.map(\.year).min() ?? 0
        let after = films.filter { one in
            switch one.part {
            case .alone: false
            case .number: true
            case .subtitle: !goesOn
            case .and: goesOn || !marked || alone.isEmpty && (sequel - 10..<sequel).contains(one.year)
            case .words: !marked
            }
        }
        let next = second ?? after.map(\.year).min()
        // Of several before a numbered second, the server's first of them: Bad Boys of 1995, not of 1983 or 2003.
        let before = alone.filter { film in next.map { film.year <= $0 } ?? true }
        let known = bestKnownFirst(before.map(\.film), of: series).first
        var first = second == nil ? before.max { $0.year < $1.year } : before.first { $0.film.id == known?.id }
        if second == nil, let next, !alone.isEmpty {
            if alone.count > 1 {
                // It's the one most of the others soon follow: Avengers is 2012's, not 1998's. Else the server's first.
                let years = alone.map(\.year).sorted()
                let followers = { (year: Int) in
                    after.filter { $0.year >= year && $0.year <= year + 12 && $0.year < years.first { $0 > year } ?? .max }.count
                }
                // A later one goes on with those before it where others came between or it's written another way, as the fourth
                // Fast & Furious does from 2001's The Fast and the Furious; else it's a remake.
                let written = { (year: Int) in Set(alone.filter { $0.year == year }.map { plain(withoutThe($0.film.name)) }) }
                var runs: [(start: Int, last: Int, count: Int)] = []
                for year in Set(years).sorted() {
                    if let run = runs.last, year - run.last <= 10, followers(run.last) > 0 || written(year).isDisjoint(with: written(run.last)) {
                        runs[runs.count - 1] = (run.start, year, run.count + followers(year))
                    } else {
                        runs.append((year, year, followers(year)))
                    }
                }
                let most = runs.map(\.count).max() ?? 0, best = runs.filter { $0.count == most }
                let run = best.count == 1 ? best[0] : best.first { ($0.start...$0.last).contains(alone[0].year) }
                first = run.flatMap { run in run.count > 0 ? alone.first { $0.year == run.start } : nil } ?? alone.first
            }
            // One long before three that came together isn't theirs: the cartoon called The Lord of the Rings.
            if let one = first, next - one.year > 12, after.filter({ $0.year <= next + 5 }).count > 2 { first = nil }
        }
        let start = first?.year ?? after.map(\.year).min() ?? 0
        let all = (alone + after).filter { $0.year >= start }.sorted { ($0.year, $0.film.released ?? .distantPast) < ($1.year, $1.film.released ?? .distantPast) }
        // Of one name with nothing after to tell them by.
        let unsure = next == nil && alone.count > 1 ? alone.sorted { $0.year < $1.year }.map(\.film) : []
        return (all.map { ($0.film, $0.part) }, first?.film, unsure)
    }

    enum SeriesPart: Equatable {
        case alone, number(Int), subtitle
        /// "And" something, as each Harry Potter film's name goes on.
        case and
        case words
    }

    /// What a film's name has after its series'; nil for one of another name.
    static func part(of film: String, in series: String) -> SeriesPart? {
        let words = { (text: String) in
            // A dash on its own is a colon: Mission: Impossible - Fallout.
            text.replacingOccurrences(of: "&", with: " and ").replacingOccurrences(of: ":", with: " : ")
                .replacingOccurrences(of: "\\s[-–—]\\s", with: " : ", options: .regularExpression)
                .split { $0.isWhitespace || $0 == "-" || $0 == "–" }.map(String.init)
                .filter { $0.lowercased() != "the" && ($0 == ":" || !plain($0).isEmpty) }
        }
        var rest = words(film)
        let wanted = words(series).filter { $0 != ":" }
        guard !wanted.isEmpty else { return nil }
        for word in wanted {
            // The series' own, as in Mission: Impossible.
            if rest.first == ":" { rest.removeFirst() }
            guard let next = rest.first, plain(next) == plain(word) else { return nil }
            rest.removeFirst()
        }
        guard !rest.isEmpty else { return .alone }
        let subtitle = rest[0] == ":"
        rest.removeAll { $0 == ":" }
        if let first = rest.first?.lowercased(), ["part", "chapter", "volume", "vol."].contains(first), rest.count > 1 { rest.removeFirst() }
        let romans = ["ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii"]
        if let said = rest.first?.lowercased() {
            if let digits = Int(said), digits < 30 { return .number(digits) }
            // Wonder Woman 1984 and Blade Runner 2049.
            if Int(said) != nil, rest.count == 1 { return .subtitle }
            if let roman = romans.firstIndex(of: said) { return .number(roman + 2) }
            if let word = EpisodeRequest.words.firstIndex(of: said), rest.count == 1 { return .number(word + 1) }
        }
        return subtitle ? .subtitle : rest.count > 1 && rest[0].lowercased() == "and" ? .and : .words
    }

    /// How sure a channel is what was meant.
    enum Surety {
        /// A channel was asked for in so many words.
        case asked
        /// It's called that.
        case named
        /// Its name only starts with that.
        case near
    }

    /// The channel of that name or number: a favourite one first.
    func channels(named said: String) async throws -> (channel: LibraryTitle, surety: Surety)? {
        // "The Channel 5 channel" is Channel 5.
        let name = said.replacingOccurrences(
            of: "^((?:the\\s+)?channel\\s.*\\S)\\s+channel$", with: "$1", options: [.regularExpression, .caseInsensitive])
        let asked = ChannelRequest(name)
        // Their own list, as a search leaves out all but one of a number and most of a long list.
        async let mine = (try? items("/LiveTv/Channels", ["IsFavorite": "true", "AddCurrentProgram": "false", "Limit": "200"], within: 5)) ?? []
        // One that is called that comes first: Channel 4, Disney Channel. Without "the", which a server would look for too.
        async let byName = search(Self.withoutThe(name), [.channel])
        let other = asked == nil ? [] : try await search(asked!.channel, [.channel]).filter(\.isChannel)
        let found = try await byName.filter(\.isChannel), favourites = await mine.filter(\.isChannel)
        let surety = asked == nil ? Surety.named : .asked
        let bare = asked?.channel ?? ChannelRequest.withoutLive(name) ?? name
        let isNumber = asked?.isNumber ?? false
        if let one = favourites.first(where: { Self.isChannel($0, called: name) })
            ?? favourites.first(where: { isNumber ? $0.channelNumber == bare : Self.isChannel($0, called: bare) }) { return (one, surety) }
        // Those that only start with it, where that leaves one: "ABC 7 New York" for ABC.
        let near = isNumber ? [] : favourites.filter { Self.isChannel($0, startingWith: bare) }
        let stations = near.filter { Self.isStation($0, of: bare) }
        if stations.count == 1 { return (stations[0], surety) }
        let called = found.filter { Self.isChannel($0, called: name) }
        // Beside one that plays the title round the clock, another of the name does too: "CM: Game of Thrones FHD".
        if asked == nil, !Self.isNetwork(name), !called.contains(where: \.favourite), let loop = called.first(where: Self.isLoop) { return (loop, surety) }
        if let one = Self.best(of: called) { return (one, surety) }
        if let one = Self.best(of: await otherwise(Self.withoutThe(name), [.channel]).filter(\.isChannel)) { return (one, surety) }
        if let live = ChannelRequest.withoutLive(name), let one = try await channels(named: live) { return (one.channel, asked == nil ? one.surety : .asked) }
        let meant = isNumber ? other.filter { $0.channelNumber == bare } : other.filter { asked != nil && Self.isChannel($0, called: bare) }
        if let one = Self.best(of: meant) { return (one, surety) }
        return near.count == 1 ? (near[0], asked == nil ? .near : .asked) : nil
    }

    /// Of the same channel listed more than once, as in HD and 4K: a favourite, else the first.
    private static func best(of channels: [LibraryTitle]) -> LibraryTitle? {
        channels.first { $0.favourite } ?? channels.first
    }

    /// As it's listed, or without what lists put around a name: "US: ABC HD" is ABC.
    static func isChannel(_ channel: LibraryTitle, called name: String) -> Bool {
        let wanted = plain(withoutThe(name))
        guard !wanted.isEmpty else { return false }
        if plain(withoutThe(channel.name)) == wanted { return true }
        let bare = withoutThe(unwrapped(channel.name))
        return plain(bare) == wanted || numbered(bare) == numbered(withoutThe(name))
    }

    private static func isChannel(_ channel: LibraryTitle, startingWith name: String) -> Bool {
        let wanted = words(withoutThe(name)), own = words(withoutThe(unwrapped(channel.name)))
        return !wanted.isEmpty && own.count > wanted.count && own.starts(with: wanted) && !isLoop(channel)
    }

    /// Whether it's a local station of the network: "ABC 7 New York", "Fox WNYW", but not "Fox Sports 1".
    private static func isStation(_ channel: LibraryTitle, of network: String) -> Bool {
        guard ["abc", "nbc", "cbs", "fox", "pbs", "cw", "telemundo", "univision"].contains(plain(withoutThe(network))) else { return false }
        let rest = words(withoutThe(unwrapped(channel.name))).dropFirst()
        let others: Set<String> = ["news", "sports", "sport", "business", "weather", "soccer", "deportes", "movies", "kids", "family", "live", "golf"]
        return others.isDisjoint(with: rest) && rest.contains { word in
            Int(word).map { $0 < 100 } ?? (word.range(of: "^[kw][a-z]{2,3}$", options: .regularExpression) != nil)
        }
    }

    private static func unwrapped(_ name: String) -> String {
        var bare = name.replacingOccurrences(
            of: "^\\s*(?:[\\[(|]\\s*[A-Za-z]{2,3}\\s*[\\])|]|[A-Za-z]{2,3}\\s*[:|]|[A-Z]{2,3}\\s+[-–]\\s)\\s*", with: "", options: .regularExpression)
        bare = bare.replacingOccurrences(
            of: "(?i)[\\[(]?\\b(?:fhd|uhd|hd|sd|4k|8k|hevc|h\\.?26[45]|raw|1080[pi]|720p|2160p|50 ?fps|60 ?fps)\\b[\\])]?", with: " ",
            options: .regularExpression)
        return bare.replacingOccurrences(of: loop, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    private static let loop = "\\b24\\s*[/x-]\\s*7\\b"

    private static func isLoop(_ channel: LibraryTitle) -> Bool {
        channel.name.range(of: loop, options: .regularExpression) != nil
    }

    private static let networks: Set<String> = [
        "abc", "nbc", "cbs", "fox", "pbs", "cw", "cnn", "msnbc", "cnbc", "espn", "tnt", "tbs", "hbo", "amc", "usa", "fx", "tlc", "mtv",
        "bet", "bravo", "syfy", "showtime", "starz", "bbc", "itv", "sky", "dazn", "cbc", "ctv", "tsn", "tf1", "rtl", "zdf", "ard", "rai",
    ]

    /// By its first word, as "ESPN 2" and "Fox News"; it's asked only of a name some channel has.
    private static func isNetwork(_ name: String) -> Bool {
        withoutThe(name).lowercased().split(separator: " ").first.map { networks.contains(String($0)) } ?? false
    }

    /// What was said beside a title, for the log, which has no titles: a year, "movie", "the first" and the like.
    static func manner(of said: String) -> String {
        let words = said.trimmingCharacters(in: .whitespacesAndNewlines)
        var manner: [String] = []
        if let asked = PlaylistRequest(words) { return asked.shuffled ? "a playlist, shuffled" : "a playlist" }
        if let asked = EpisodeRequest(words) { manner.append(asked.manner) }
        if let asked = VersionRequest(words) { manner.append(asked.isOriginal ? "the original" : "a remake") } else if let asked = SequelRequest(words) ?? (manner.isEmpty ? SequelRequest(bare: words) : nil) {
            let which = switch asked.pick {
            case .number(let number): "number \(number) of a series"
            case .last(let back): back == 1 ? "the latest of a series" : "the latest of a series but \(back - 1)"
            case .random: "a random one of a series"
            case .next: "the next of a series"
            }
            manner.append(which)
        }
        if ChannelRequest(words) != nil { manner.append("a channel") }
        if let (_, kind) = splitKind(words) { manner.append(kind == .film ? "a film" : "a show") }
        if splitYear(words) != nil { manner.append("a year") }
        return manner.isEmpty ? "a name alone" : manner.joined(separator: ", ")
    }

    /// The words to search the app for where several are meant: a title alone, without "the movie".
    static func searchWords(for said: String, found: [LibraryTitle]) -> String {
        let words = said.trimmingCharacters(in: .whitespacesAndNewlines)
        if !called(words, in: found).isEmpty { return words }
        if let asked = EpisodeRequest(words) { return asked.show }
        if let asked = VersionRequest(words) { return asked.title }
        if let asked = SequelRequest(words) { return asked.series }
        if let asked = SequelRequest(bare: words) { return splitKind(asked.series)?.rest ?? asked.series }
        return splitKind(words)?.rest ?? words
    }

    /// The id of what stands for those words, as Siri asks for one.
    static func searchId(_ words: String) -> String { "search|" + words }

    /// The link to the app's Search with the words such an id has; nil for a title's.
    static func searchLink(id: String) -> URL? {
        guard id.hasPrefix("search|") else { return nil }
        return URL(string: "aiostreams://search?q=\(encoded(String(id.dropFirst(7))))")
    }

    func titles(ids: [String]) async throws -> [LibraryTitle] {
        guard !ids.isEmpty else { return [] }
        let found = try await items("/Items", ["Ids": ids.joined(separator: ","), "Fields": Self.fields])
        return ids.compactMap { id in found.first { $0.id == id } }
    }

    /**
     * Where a show goes on: the server's next episode, which knows of what was watched out of order, else the first not
     * watched. One watched to its end starts again. Not one with an episode to come: its first, once begun, would be what the
     * server goes on with when that airs, so nil.
     */
    private func episodeToPlay(ofShow id: String) async throws -> LibraryTitle? {
        // AIOMetadata's server can take 10 seconds to work it out.
        if let next = try await items("/Shows/NextUp", ["SeriesId": id, "Limit": "1"], within: 20).first { return next }
        return Self.again(try await episodes(ofShow: id, season: nil), isUpcoming: known?.upcoming.contains { $0.id == id } ?? false)
    }

    static func again(_ all: [LibraryTitle], isUpcoming: Bool = false, now: Date = Date()) -> LibraryTitle? {
        let (aired, isMore) = aired(inOrder(all), now: now)
        if let next = aired.first(where: { !$0.watched }) { return next }
        return isMore || isUpcoming ? nil : aired.first
    }

    /// The page's link that plays a title from where it was stopped: for a show the episode to go on with, or its page where
    /// there is none.
    func playLink(id: String, isShow: Bool) async throws -> URL? {
        // The page starts a playlist as its own Play does: in its order, from the first not watched.
        if Self.playlistName(id: id) != nil {
            let parts = id.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false)
            let path = parts[1].isEmpty ? "" : "/\(Self.encoded(String(parts[1])))"
            return URL(string: "aiostreams://playlist\(path)?server=\(Self.encoded(account.server))\(parts[2] == "1" ? "&shuffle=1" : "")")
        }
        guard isShow else {
            let title = try await titles(ids: [id]).first
            return link("play", id, startMs: title?.resumeMs ?? 0)
        }
        let next = try await episodeToPlay(ofShow: id)
        return next.map { link("play", $0.id, startMs: $0.resumeMs) } ?? link("item", id, startMs: 0)
    }

    private static let fields = "Overview,Genres"

    private func search(_ name: String, _ kinds: [Kind]) async throws -> [LibraryTitle] {
        try await items("/Items", [
            "SearchTerm": name, "Recursive": "true", "IncludeItemTypes": kinds.map(\.rawValue).joined(separator: ","),
            "Limit": kinds == [.channel] ? "100" : "24", "Fields": Self.fields,
        ])
    }

    private func items(_ path: String, _ query: [String: String], within seconds: TimeInterval = 10) async throws -> [LibraryTitle] {
        let all = query.merging(["userId": account.user]) { mine, _ in mine }
        let text = all.sorted { $0.key < $1.key }.map { "\($0.key)=\(Self.encoded($0.value))" }.joined(separator: "&")
        guard let url = URL(string: "\(account.server)\(path)?\(text)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url, timeoutInterval: seconds)
        request.setValue(account.authorization, forHTTPHeaderField: "Authorization")
        let answer = try JSONSerialization.jsonObject(with: try await load(request)) as? [String: Any]
        let titles = ((answer?["Items"] as? [[String: Any]]) ?? []).compactMap { LibraryTitle($0, server: account.server) }
        // A film or show two catalogs have under ids of their own is one, not two to choose from.
        var known = Set<String>()
        return titles.filter { title in
            guard !title.isEpisode, !title.isChannel, let year = title.year, query["Ids"] == nil else { return true }
            return known.insert("\(title.isShow)|\(Self.plain(title.name))|\(year)").inserted
        }
    }

    private static func fetch(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private func link(_ route: String, _ id: String, startMs: Int) -> URL? {
        let start = startMs > 0 ? "&start=\(startMs)" : ""
        return URL(string: "aiostreams://\(route)/\(Self.encoded(id))?server=\(Self.encoded(account.server))\(start)")
    }

    static func called(_ name: String, in titles: [LibraryTitle]) -> [LibraryTitle] {
        let exact = called(name, among: titles, \.name)
        return exact.isEmpty ? titles.filter { $0.isChannel && isChannel($0, called: name) } : exact
    }

    /// Those called just that, else with a number written another way.
    private static func called<Title>(_ name: String, among titles: [Title], _ nameOf: (Title) -> String) -> [Title] {
        let wanted = plain(withoutThe(name)), bare = numbered(withoutThe(name))
        guard !wanted.isEmpty else { return [] }
        var exact = titles.filter { plain(withoutThe(nameOf($0))) == wanted }
        // "The Descent" isn't Descent where there's both.
        let said = words(name), start = words(withoutThe(name))
        if said.first == "the", exact.contains(where: { words(nameOf($0)) == said }) { exact = exact.filter { words(nameOf($0)) == said } }
        // Nor is The King's Man "Kingsman", which others' names start with.
        if !exact.contains(where: { words(withoutThe(nameOf($0))) == start }),
           titles.filter({ words(withoutThe(nameOf($0))).starts(with: start) }).count > 1 { return [] }
        return exact.isEmpty ? titles.filter { numbered(withoutThe(nameOf($0))) == bare } : exact
    }

    static func words(_ text: String) -> [String] {
        text.replacingOccurrences(of: "&", with: " and ").replacingOccurrences(of: "['’]", with: "", options: .regularExpression)
            .split { $0.isWhitespace || $0.isPunctuation || $0.isSymbol }.map { plain(String($0)) }.filter { !$0.isEmpty }
    }

    /// As `plain`, with a number after the first word the same in words, digits and Roman numerals.
    private static func numbered(_ text: String) -> String {
        words(text).enumerated().map { $0.offset == 0 ? $0.element : digits($0.element) }.joined(separator: " ")
    }

    /// Without case, accents or punctuation, which speech doesn't give.
    static func plain(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "&", with: "and")
        return String(String.UnicodeScalarView(folded.unicodeScalars.filter(CharacterSet.alphanumerics.contains)))
    }

    /// People leave it out of a title, and put it before one: "the Fargo movie".
    private static func withoutThe(_ name: String) -> String {
        name.lowercased().hasPrefix("the ") ? String(name.dropFirst(4)) : name
    }

    /// "the Fargo movie", "Fargo the TV show" and "the film Fargo": the title, and which kind was said.
    static func splitKind(_ name: String) -> (rest: String, kind: Kind)? {
        // English, and what Spanish, Portuguese, Italian, French and German say.
        let kinds: [(Kind, String)] = [
            (.film, "movie|film|filme|pel[ií]cula"),
            (.show, "(?:tv |television )?(?:show|series)|s[eé]rie|serie tv"),
        ]
        for (kind, words) in kinds {
            for pattern in ["^(.*?\\S),?\\s+(?:the\\s+)?(?:\(words))$", "^(?:the\\s+)?(?:\(words))\\s+(?:called\\s+|named\\s+)?(\\S.*)$"] {
                guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                      let match = regex.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
                      let title = Range(match.range(at: 1), in: name) else { continue }
                let rest = withoutThe(String(name[title])).replacingOccurrences(
                    of: "\\s+the$", with: "", options: [.regularExpression, .caseInsensitive])
                if !rest.isEmpty, rest.lowercased() != "the" { return (rest, kind) }
            }
        }
        return nil
    }

    /// The year said last, or first: "Dune 1984", "the 1984 Dune".
    static func splitYear(_ name: String) -> (rest: String, year: Int)? {
        let words = withoutThe(name).split(separator: " ")
        guard words.count > 1 else { return nil }
        for (word, rest) in [(words[words.count - 1], words.dropLast()), (words[0], words.dropFirst())] {
            let said = word.trimmingCharacters(in: CharacterSet(charactersIn: "()"))
            if said.count == 4, let year = Int(said), (1880...2100).contains(year) { return (rest.joined(separator: " "), year) }
        }
        return nil
    }

    static func encoded(_ text: String) -> String {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return text.addingPercentEncoding(withAllowedCharacters: plain) ?? ""
    }
}
