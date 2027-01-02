import Foundation

/**
 * The best of a title's YouTube trailers: the page's language first, then English, and of those the largest picture.
 * The metadata names one, picked without a look at its size, in English where it knows no other, and sometimes gone
 * from YouTube. So YouTube's search is asked for the title's others (`TrailerMatch`). As Nuvio ranks its trailers by
 * language and size, which it has from TMDB with a key of its own. With nothing surely better, the metadata's plays.
 */
enum TrailerFinder {
    /// What the page asks for (`youtube-resolve`, patches/web/0215).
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
        guard let title = request.title, let language = TrailerMatch.words(for: title.language) else {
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
        let ownSpoken = own.map { isSpoken($0, title, language) } ?? false
        // In the language and as large as they come: nothing to search for.
        if let own, ownSpoken, size(own, uhd: request.uhd) >= largest(request.uhd) { return own }
        let until = Date().addingTimeInterval(8)
        var found = await best(title, language, over: ownSpoken ? own : nil, request, until: until)
        // None in the language: the largest in English, unless the metadata's is in a third one.
        if found.best == nil, !ownSpoken, !language.english, own.map({ isSpoken($0, title, .english) }) ?? true {
            let complete = found.complete
            found = await best(title, .english, over: own, request, until: until)
            found.complete = found.complete && complete
        }
        func shown(_ stream: YouTube.Stream?) -> String { stream.map { "\($0.width) wide, \"\($0.title ?? "?")\"" } ?? "not found" }
        EngineLogBook.note("[trailer] \"\(title.name)\" (\(title.year)), \(title.language): \(found.matches) more"
            + (found.complete ? "; " : ", not all answered; ")
            + (found.best.map { "took \($0.id) (\(shown($0.stream))) over" } ?? "kept")
            + " the metadata's \(request.id) (\(shown(own)))")
        // Kept only as the answer to the whole question: not where one that went unanswered could be larger.
        if let best = found.best {
            if found.complete || size(best.stream, uhd: request.uhd) >= largest(request.uhd) {
                TrailerPicks.keep(best.id, for: key, own: false)
            }
        } else if found.complete, own != nil {
            TrailerPicks.keep(request.id, for: key, own: true)
        }
        return found.best?.stream ?? own
    }

    /// The metadata's trailer is in the language, as YouTube or its title says.
    private static func isSpoken(_ stream: YouTube.Stream, _ title: TrailerTitle, _ language: TrailerMatch) -> Bool {
        if let spoken = stream.originalLanguage { return language.isCode(spoken) }
        return language.isSpoken(in: stream.title ?? "", besides: title)
    }

    private struct Found {
        /// Better than the one it was to beat.
        var best: (id: String, stream: YouTube.Stream)?
        var matches = 0
        /// YouTube answered everything it was asked.
        var complete = true
    }

    /// The largest of the title's trailers in a language, where it's larger than `own`, which is in the language too.
    private static func best(_ title: TrailerTitle, _ language: TrailerMatch, over own: YouTube.Stream?, _ request: Request,
                             until: Date) async -> Found {
        guard let search = language.search else { return Found() }
        guard var uploads = await others(title, language, search, besides: request.id) else { return Found(complete: false) }
        // The search marks those in 4K: first, and the others only while there's none in 1080p.
        if request.uhd { uploads = uploads.filter(\.uhd) + uploads.filter { !$0.uhd } }
        var found = Found(matches: uploads.count)
        var size = own.map { self.size($0, uhd: request.uhd) } ?? -1
        var refusals = 0
        // One after another, until one is as large as they come, to ask YouTube for few. The first wins a tie.
        for upload in uploads.prefix(5) {
            if !upload.uhd, size >= largest(false) { break }
            guard until.timeIntervalSinceNow > 1 else { found.complete = false; break }
            guard let stream = await YouTube.stream(for: upload.id, within: min(6, until.timeIntervalSinceNow), quick: true) else {
                found.complete = false
                refusals += 1
                continue
            }
            // It plays in another language, whatever its title says.
            if let spoken = stream.originalLanguage, language.english || language.dubs, !language.isCode(spoken) { continue }
            let its = self.size(stream, uhd: request.uhd)
            if its > size { (found.best, size) = ((upload.id, stream), its) }
            if size >= largest(request.uhd) { break }
        }
        // YouTube answers none of them: it isn't asked for more for a while.
        if refusals > 1, refusals == min(5, uploads.count) { paused.pause(for: pause) }
        return found
    }

    private static func largest(_ uhd: Bool) -> Int { uhd ? 4 : 2 }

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

    /// The title's other trailers in a language, in the search's order; nil where YouTube couldn't be asked, which
    /// says nothing of the title.
    private static func others(_ title: TrailerTitle, _ language: TrailerMatch, _ words: String,
                               besides id: String) async -> [TrailerUpload]? {
        guard paused.over else { return nil }
        // English ones go by the title's own name, unless that's in letters English doesn't have.
        let name = language.english ? title.original.flatMap { $0.canBeConverted(to: .isoLatin1) ? $0 : nil } ?? title.name : title.name
        do {
            let uploads = try await search("\(name) \(words) \(title.year)", region: language.region)
            return uploads.filter { $0.id != id && language.accepts($0, for: title) }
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

    /// Answered in English, whichever language is searched for, as the uploads' age is read from it.
    static func search(_ text: String, region: String) async throws -> [TrailerUpload] {
        let client: [String: Any] = ["clientName": "WEB", "clientVersion": "2.20241210.00.00", "hl": "en", "gl": region]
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
                                  seconds: seconds(text(video["lengthText"])), age: text(video["publishedTimeText"]),
                                  uhd: badges(video).contains("4K"))]
        }
        // The results come under `contents`; a page's other parts hold none of their own.
        return ["contents", "twoColumnSearchResultsRenderer", "primaryContents", "sectionListRenderer", "itemSectionRenderer"]
            .compactMap { fields[$0] }.flatMap(uploads)
    }

    private static func badges(_ video: [String: Any]) -> [String] {
        (video["badges"] as? [[String: Any]] ?? []).compactMap {
            ($0["metadataBadgeRenderer"] as? [String: Any])?["label"] as? String
        }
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
