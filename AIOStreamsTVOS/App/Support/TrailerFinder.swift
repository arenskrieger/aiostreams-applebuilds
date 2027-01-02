import Foundation

/**
 * The best of a title's YouTube trailers: the page's language first, then the largest picture. The metadata names
 * one, picked without a look at its size and in English where it knows no other, so YouTube's search is asked for
 * the title's other trailers in the page's language (`TrailerMatch`). As Nuvio ranks its trailers by language and
 * size, which it has from TMDB with a key of its own. With nothing surely better, the metadata's trailer plays.
 */
enum TrailerFinder {
    /// What the page asks for (`youtube-resolve`, patches/web/0216).
    struct Request {
        /// The metadata's trailer.
        var id: String
        /// Missing for a video that isn't a title's first trailer, which plays as it is.
        var title: TrailerTitle?
        /// The page's 4K trailers switch.
        var uhd: Bool
    }

    /// What plays, and the language its original audio is in; answers on the main thread.
    static func resolve(_ request: Request, done: @escaping (YouTube.Stream?) -> Void) {
        guard valid(request.id) else { return YouTube.resolve(request.id, done: done) }
        Task.detached {
            var stream = await pick(request)
            let played = await TrailerPlaylists.shared.playlist(for: stream, uhd: request.uhd)
            if let played { stream = YouTube.Stream(url: played.absoluteString, originalLanguage: stream?.originalLanguage) }
            let found = stream
            await MainActor.run {
                if let found, let url = URL(string: found.url) {
                    YouTube.remember(found.originalLanguage, of: url)
                    TrailerPlaylists.shared.hd(of: url).map { YouTube.remember(found.originalLanguage, of: $0) }
                }
                done(found)
            }
        }
    }

    private static func valid(_ id: String) -> Bool {
        id.range(of: #"^[A-Za-z0-9_-]{11}$"#, options: .regularExpression) != nil
    }

    static func pick(_ request: Request) async -> YouTube.Stream? {
        guard let title = request.title, let words = TrailerMatch.words(for: title.language) else {
            return await YouTube.stream(for: request.id)
        }
        let key = [title.name, String(title.year), title.series ? "show" : "film", title.language, request.uhd ? "4k" : "hd",
                   request.id].joined(separator: "|")
        if let kept = TrailerPicks.kept(key) {
            if kept == request.id { return await YouTube.stream(for: request.id) }
            if let stream = await YouTube.stream(for: kept, within: 6, quick: true) { return stream }
            TrailerPicks.forget(key)
        }
        let own = await YouTube.stream(for: request.id)
        let ownSpoken = own.map {
            $0.originalLanguage?.lowercased().hasPrefix(title.language.lowercased().prefix(2)) == true
                || words.isSpoken(in: $0.title ?? "")
        } ?? false
        let ownSize = own.map { size($0, uhd: request.uhd) } ?? -1
        let largest = request.uhd ? 4 : 2
        // In the language and as large as they come: nothing to search for.
        if ownSpoken, ownSize >= largest { return own }
        guard let uploads = await others(title, words: words, besides: request.id) else { return own }
        // One after another, in the search's order, until one is as large as they come, to ask YouTube for few. The
        // first wins a tie, and the metadata's own one wins it where it's in the language.
        var best: (id: String, stream: YouTube.Stream)?
        var unanswered = 0
        let until = Date().addingTimeInterval(6)
        for upload in uploads {
            guard until.timeIntervalSinceNow > 1 else { unanswered += 1; break }
            guard let stream = await YouTube.stream(for: upload.id, within: until.timeIntervalSinceNow, quick: true) else {
                unanswered += 1
                continue
            }
            if best.map({ size(stream, uhd: request.uhd) > size($0.stream, uhd: request.uhd) }) ?? true { best = (upload.id, stream) }
            if size(stream, uhd: request.uhd) >= largest { break }
        }
        let bestSize = best.map { size($0.stream, uhd: request.uhd) } ?? -1
        let ownWins = own != nil && (best == nil || ownSpoken && ownSize >= bestSize)
        func shown(_ stream: YouTube.Stream?) -> String { stream.map { "\($0.width) wide, \"\($0.title ?? "?")\"" } ?? "not found" }
        EngineLogBook.note("[trailer] \"\(title.name)\" (\(title.year)): \(uploads.count) more in \(title.language)"
            + (unanswered > 0 ? ", \(unanswered) without an answer; " : "; ")
            + (ownWins ? "kept the metadata's \(request.id) (\(shown(own)))"
                : "took \(best?.id ?? "none") (\(shown(best?.stream))) over the metadata's \(request.id) (\(shown(own)))"))
        // YouTube answers none of them: it isn't asked for more for a while.
        if !uploads.isEmpty, unanswered == uploads.count { paused.pause(for: pause) }
        // Kept only as the answer to the whole question: not where one that went unanswered could be larger.
        if unanswered == 0 || bestSize >= largest, let chosen = ownWins ? request.id : best?.id {
            TrailerPicks.keep(chosen, for: key, own: ownWins)
        }
        return ownWins ? own : best?.stream
    }

    /// How large a trailer plays, in steps, so a picture cropped to 3840 by 1600 counts as one of 3840 by 2160.
    private static func size(_ stream: YouTube.Stream, uhd: Bool) -> Int {
        switch stream.width {
        case 3000...: return uhd ? 4 : 2
        case 2300..<3000: return uhd ? 3 : 2
        case 1700..<2300: return 2
        case 1200..<1700: return 1
        default: return 0
        }
    }

    // MARK: YouTube's search

    /// After a refusal YouTube isn't searched for this long; the metadata's trailers go on playing.
    private static let pause: TimeInterval = 10 * 60
    private static let paused = PausedUntil()

    private final class PausedUntil: @unchecked Sendable {
        private let lock = NSLock()
        private var date = Date.distantPast
        var over: Bool { lock.withLock { date < Date() } }
        func pause(for seconds: TimeInterval) { lock.withLock { date = Date().addingTimeInterval(seconds) } }
    }

    /// The title's other trailers in the language, in the search's order; nil where YouTube couldn't be asked, which
    /// says nothing of the title.
    private static func others(_ title: TrailerTitle, words: TrailerMatch, besides id: String) async -> [TrailerUpload]? {
        guard paused.over else { return nil }
        do {
            let uploads = try await search("\(title.name) \(words.search) \(title.year)", language: title.language)
            return Array(uploads.filter { $0.id != id && words.accepts($0, for: title) }.prefix(5))
        } catch {
            EngineLogBook.note("[trailer] \"\(title.name)\": YouTube's search failed (\(error.localizedDescription))")
            if error is Refused { paused.pause(for: pause) }
            return nil
        }
    }

    private struct Refused: LocalizedError { var errorDescription: String? { "HTTP 429 or 403" } }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        return URLSession(configuration: config)
    }()

    static func search(_ text: String, language: String) async throws -> [TrailerUpload] {
        let code = String(language.prefix { $0 != "-" && $0 != "_" }).lowercased()
        let client: [String: Any] = ["clientName": "WEB", "clientVersion": "2.20241210.00.00", "hl": code, "gl": code.uppercased()]
        var request = URLRequest(url: URL(string: "https://www.youtube.com/youtubei/v1/search?prettyPrint=false")!)
        request.httpMethod = "POST"
        // `params`: videos only.
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "query": text, "params": "EgIQAQ==", "context": ["client": client],
        ] as [String: Any])
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 200
        if status == 429 || status == 403 { throw Refused() }
        guard (200..<300).contains(status) else { throw URLError(.badServerResponse) }
        return uploads(in: try JSONSerialization.jsonObject(with: data))
    }

    /// Every video of the search's answer, in its order, wherever in it YouTube keeps them.
    private static func uploads(in answer: Any) -> [TrailerUpload] {
        if let list = answer as? [Any] { return list.flatMap(uploads) }
        guard let fields = answer as? [String: Any] else { return [] }
        if let video = fields["videoRenderer"] as? [String: Any] {
            guard let id = video["videoId"] as? String, valid(id) else { return [] }
            return [TrailerUpload(id: id, title: text(video["title"]), channel: text(video["ownerText"]),
                                  seconds: seconds(text(video["lengthText"])))]
        }
        // The results come under `contents`; a page's other parts hold none of their own.
        return ["contents", "twoColumnSearchResultsRenderer", "primaryContents", "sectionListRenderer", "itemSectionRenderer"]
            .compactMap { fields[$0] }.flatMap(uploads)
    }

    private static func text(_ field: Any?) -> String {
        guard let field = field as? [String: Any] else { return "" }
        if let text = field["simpleText"] as? String { return text }
        return (field["runs"] as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }.joined()
    }

    /// "2:36", or "1:02:36".
    private static func seconds(_ length: String) -> Int {
        length.split(separator: ":").reduce(0) { $0 * 60 + (Int($1) ?? 0) }
    }
}

/// Each title's pick, kept across launches, so YouTube is searched once for a title rather than each time its card
/// is rested on. Looked for again after a while, sooner where nothing better was found, as a new film's come out.
enum TrailerPicks {
    private static let key = "aiostreams.trailerPicks"
    private static let most = 400
    private static let days = (found: 30.0, own: 3.0)
    private static let lock = NSLock()

    static func kept(_ title: String) -> String? {
        lock.withLock {
            guard let pick = all[title], let id = pick["id"] as? String, let until = pick["until"] as? Date,
                  until > Date() else { return nil }
            return id
        }
    }

    static func keep(_ id: String, for title: String, own: Bool) {
        lock.withLock {
            var picks = all.filter { ($0.value["until"] as? Date ?? .distantPast) > Date() }
            picks[title] = ["id": id, "until": Date().addingTimeInterval((own ? days.own : days.found) * 86_400)]
            if picks.count > most {
                let oldest = picks.sorted { ($0.value["until"] as? Date ?? .distantPast) < ($1.value["until"] as? Date ?? .distantPast) }
                for (title, _) in oldest.prefix(picks.count - most) { picks[title] = nil }
            }
            UserDefaults.standard.set(picks, forKey: key)
        }
    }

    static func forget(_ title: String) {
        lock.withLock {
            var picks = all
            picks[title] = nil
            UserDefaults.standard.set(picks, forKey: key)
        }
    }

    private static var all: [String: [String: Any]] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: [String: Any]] ?? [:]
    }
}
