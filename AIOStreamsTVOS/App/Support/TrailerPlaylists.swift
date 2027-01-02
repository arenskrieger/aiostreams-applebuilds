import Foundation
#if canImport(Network)
import Network
import VideoToolbox
#endif

/**
 * YouTube's playlist for a trailer, cut to the sizes wanted. YouTube's own lists H.264 up to 1080p and VP9 up to 4K,
 * which AVPlayer skips until the app has registered tvOS's VP9 decoder (from tvOS 26.2), and once it has, picks from
 * freely, HDR included. So a trailer larger than 1080p gets two playlists, served on the device itself: VP9 from 720p
 * to 4K without HDR, as Nuvio leaves HDR out, and H.264 alone, which the player goes back to should the other show
 * no picture (`AetherPlayer.watchTrailer`). Their media come from YouTube. Neither lists AV1, whose picture stays
 * black on an Apple TV (AE#1144).
 */
final class TrailerPlaylists: @unchecked Sendable {
    static let shared = TrailerPlaylists()

    /// One trailer's playlists, by the random part of their address.
    private struct Entry {
        var uhd: String?
        var hd: String
    }

    private static let uhdName = "4k.m3u8"
    private static let hdName = "hd.m3u8"
    /// Kept: the page asks again for a trailer after an hour, and holds few at once.
    private static let most = 60

    private let lock = NSLock()
    private var entries: [String: Entry] = [:]
    private var order: [String] = []
    /// VP9 has been registered, so YouTube's own playlist isn't H.264 to AVPlayer any more.
    private var registered = false
    private var refused = false
    /// 4K trailers in a row that didn't show.
    private var failures = 0
    private let server = PlaylistServer()

    private init() {
        server.answer = { [weak self] path in self?.text(at: path) }
    }

    /// The playlist for a trailer, or nil where YouTube's own does: a trailer of 1080p or less, or the switch off.
    func playlist(for stream: YouTube.Stream?, uhd wanted: Bool) async -> URL? {
        guard let stream, stream.hls, let address = URL(string: stream.url) else { return nil }
        let uhd = wanted && stream.width > 1920 && canPlayVP9()
        guard uhd || lock.withLock({ registered }) else { return nil }
        var request = URLRequest(url: address)
        request.timeoutInterval = 6
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode ?? 200 == 200,
              let hd = Self.cut(String(decoding: data, as: UTF8.self), to: .hd) else {
            EngineLogBook.note("[trailer] YouTube's playlist didn't load or lists no H.264; its own address plays")
            return nil
        }
        let larger = uhd ? Self.cut(String(decoding: data, as: UTF8.self), to: .uhd) : nil
        guard let port = await server.start() else {
            EngineLogBook.note("[trailer] no address on the device for the playlist; YouTube's own plays")
            return nil
        }
        let token = (0..<8).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
        lock.withLock {
            entries[token] = Entry(uhd: larger, hd: hd)
            order.append(token)
            while order.count > Self.most { entries[order.removeFirst()] = nil }
        }
        return URL(string: "http://127.0.0.1:\(port)\(YouTube.ownPath)\(token)/\(larger == nil ? Self.hdName : Self.uhdName)")
    }

    /// The same trailer without VP9, for an address of its 4K playlist.
    func hd(of url: URL) -> URL? {
        guard YouTube.serves(url), url.lastPathComponent == Self.uhdName else { return nil }
        return url.deletingLastPathComponent().appendingPathComponent(Self.hdName)
    }

    /// The address as the server has it now: it can come back at another port after the app was away.
    func current(_ address: String) -> String {
        guard var parts = URLComponents(string: address), parts.host == "127.0.0.1", parts.path.hasPrefix(YouTube.ownPath),
              let port = server.port else { return address }
        parts.port = Int(port)
        return parts.string ?? address
    }

    /// A 4K trailer didn't show. Where it's VP9 itself (`lasting`), or the second in a row, the rest of this run plays
    /// H.264; true then.
    func notShown(lasting: Bool) -> Bool {
        lock.withLock {
            failures += 1
            if lasting || failures > 1 { refused = true }
            return refused
        }
    }

    func shown(_ url: URL) {
        if hd(of: url) != nil { lock.withLock { failures = 0 } }
    }

    /// tvOS closes the app's sockets while it's away.
    func appWillEnterForeground() { server.restart() }

    private func canPlayVP9() -> Bool {
        if lock.withLock({ refused }) { return false }
        #if canImport(VideoToolbox)
        if #available(tvOS 26.2, *) {
            lock.withLock {
                if !registered { VTRegisterSupplementalVideoDecoderIfAvailable(kCMVideoCodecType_VP9) }
                registered = true
            }
            if VTIsHardwareDecodeSupported(kCMVideoCodecType_VP9) { return true }
            EngineLogBook.note("[trailer] no VP9 decoder on this Apple TV: trailers play in 1080p at most")
            lock.withLock { refused = true }
        }
        return false
        #else
        return true
        #endif
    }

    private func text(at path: String) -> String? {
        guard path.hasPrefix(YouTube.ownPath) else { return nil }
        let parts = path.dropFirst(YouTube.ownPath.count).split(separator: "/").map(String.init)
        guard parts.count == 2, let entry = lock.withLock({ entries[parts[0]] }) else { return nil }
        switch parts[1] {
        case Self.uhdName: return entry.uhd
        case Self.hdName: return entry.hd
        default: return nil
        }
    }

    // MARK: The playlist

    enum Sizes { case uhd, hd }

    /// The playlist with only the variants wanted, the largest first, which AVPlayer starts with; nil with none.
    static func cut(_ master: String, to sizes: Sizes) -> String? {
        var head: [String] = []
        var variants: [(width: Int, rate: Int, lines: [String])] = []
        var pending: String?
        for line in master.split(whereSeparator: \.isNewline).map(String.init) {
            if line.hasPrefix("#EXT-X-STREAM-INF:") {
                pending = line
            } else if line.hasPrefix("#") {
                // The pictures for fast forwarding are in every format too.
                if !line.hasPrefix("#EXT-X-I-FRAME-STREAM-INF") { head.append(line) }
            } else if let info = pending {
                pending = nil
                let codecs = attribute("CODECS", of: info) ?? ""
                let width = Int((attribute("RESOLUTION", of: info) ?? "").prefix { $0 != "x" }) ?? 0
                let standard = ["SDR", nil].contains(attribute("VIDEO-RANGE", of: info))
                let fits = sizes == .uhd ? codecs.contains("vp09.00") && width >= 1200 : codecs.contains("avc1")
                if fits, standard {
                    variants.append((width, Int(attribute("BANDWIDTH", of: info) ?? "") ?? 0, [info, line]))
                }
            }
        }
        guard head.first == "#EXTM3U", !variants.isEmpty, sizes == .hd || variants.contains(where: { $0.width > 1920 })
        else { return nil }
        variants.sort { ($0.width, $0.rate) > ($1.width, $1.rate) }
        return (head + variants.flatMap(\.lines)).joined(separator: "\n") + "\n"
    }

    /// An attribute of a playlist's tag, without its quotes.
    private static func attribute(_ name: String, of line: String) -> String? {
        guard let found = line.range(of: #"(?<=[:,])\#(name)=("[^"]*"|[^,]*)"#, options: .regularExpression) else { return nil }
        return line[found].dropFirst(name.count + 1).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    }
}

#if canImport(Network)
/// Answers AVPlayer's requests for the playlists, to this device alone.
private final class PlaylistServer: @unchecked Sendable {
    /// The playlist at a path.
    var answer: (String) -> String? = { _ in nil }

    private let queue = DispatchQueue(label: "aiostreams.trailer-playlists")
    private let lock = NSLock()
    private var listener: NWListener?
    private var open: UInt16?

    /// Where it answers, or last did.
    var port: UInt16? { lock.withLock { open } }

    /// Its port, once it answers; nil where it can't.
    func start() async -> UInt16? {
        if lock.withLock({ listener != nil }), let port { return port }
        // The port the page's addresses name, where it's still free.
        if let port, await listen(on: port) { return port }
        return await listen(on: 0) ? port : nil
    }

    func restart() {
        let old = lock.withLock { () -> NWListener? in
            defer { listener = nil }
            return listener
        }
        guard let old else { return }
        old.cancel()
        Task.detached { [self] in _ = await start() }
    }

    private func listen(on port: UInt16) async -> Bool {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port) ?? .any)
        guard let listener = try? NWListener(using: parameters) else { return false }
        listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
        return await withCheckedContinuation { done in
            let once = Once(done)
            listener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    self.lock.withLock {
                        self.listener = listener
                        self.open = listener.port?.rawValue
                    }
                    once.answer(true)
                case .failed, .cancelled:
                    self.lock.withLock { if self.listener === listener { self.listener = nil } }
                    listener.cancel()
                    once.answer(false)
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
    }

    /// The first state that settles it answers; they come one after another on `queue`.
    private final class Once: @unchecked Sendable {
        private var waiting: CheckedContinuation<Bool, Never>?
        init(_ waiting: CheckedContinuation<Bool, Never>) { self.waiting = waiting }
        func answer(_ open: Bool) {
            waiting?.resume(returning: open)
            waiting = nil
        }
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        read(connection, received: Data())
    }

    /// Reads until the request's headers end, then answers once and closes.
    private func read(_ connection: NWConnection, received: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, done, error in
            guard let self else { return connection.cancel() }
            var request = received
            if let data { request.append(data) }
            if request.range(of: Data("\r\n\r\n".utf8)) != nil {
                connection.send(content: self.reply(to: String(decoding: request, as: UTF8.self)),
                                completion: .contentProcessed { _ in connection.cancel() })
            } else if done || error != nil || request.count > 16 * 1024 {
                connection.cancel()
            } else {
                self.read(connection, received: request)
            }
        }
    }

    private func reply(to request: String) -> Data {
        let line = request.prefix { !$0.isNewline }.split(separator: " ").map(String.init)
        let body = line.count > 1 ? answer(line[1]).map { Data($0.utf8) } : nil
        var head = body == nil ? "HTTP/1.1 404 Not Found\r\n" : "HTTP/1.1 200 OK\r\nContent-Type: application/vnd.apple.mpegurl\r\n"
        head += "Content-Length: \(body?.count ?? 0)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
        return Data(head.utf8) + (line.first == "HEAD" ? Data() : body ?? Data())
    }
}
#endif
