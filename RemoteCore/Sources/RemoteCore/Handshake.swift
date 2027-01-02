import Foundation
import RemoteContract
import Synchronization

/// Why there is no connection to the Mac. Handoff section 2.3 has the screen for each.
public enum ConnectFailure: Error, Equatable, Sendable {
    case notTheMac, localNetworkDenied
    /// No address answers, or the Mac fell silent.
    case unreachable
    case canceled
    case appTooOld, macTooOld
    case goodbye(GoodbyeReason, retryAfter: Duration?)
    /// A newer Mac gave a reason that this app doesn't know. `say` is its own sentence.
    case unknownGoodbye(say: String)
    /// Something is wrong in this app, or in what the Mac sent.
    case fault(String)
}

/// A Mac that has let this device in.
public struct OpenMac: Sendable {
    public let mac: PairedMac
    public let welcome: MacMessage.Welcome
    /// Needed again for the signatures of Face ID.
    public let values: ConnectionValues
    /// Everything after `welcome`, in order. For one reader.
    public let events: AsyncStream<MacConnection.Event>
    public let send: @Sendable (JSON) -> Void
    public let close: @Sendable () -> Void
}

/// Opens a connection and pairs or logs in (handoff sections 4.4 and 4.5).
public final class Handshake: Sendable {
    public enum Step: Equatable, Sendable {
        /// It goes on waiting, perhaps for the person's answer to the Local Network question. `retry()` when the app is active again.
        case waiting(localNetwork: Bool)
        /// "Choose Allow on Studio Mac".
        case waitingForAllow(macName: String)
    }

    public struct Resume: Equatable, Sendable {
        public let epoch: String, seq: Int
        public init(epoch: String, seq: Int) { self.epoch = epoch; self.seq = seq }
    }

    private static let version = 1
    /// For one answer of the Mac. The owner at the Mac has 120 seconds for Allow (section 10).
    /// The patience with a known Mac (section 3). The Local Network question was answered when it was paired.
    private static let returnPatience = Duration.seconds(5)
    private static let answerLimit = Duration.seconds(10), allowLimit = Duration.seconds(130)

    private let keys: any KeyMaker, patience: Duration
    private let finder: any MacFinder, searchLimit: Duration
    private let opening = Mutex<[MacConnection]>([])

    /// `patience`: see `MacConnection`; for the first connection only. `searchLimit`: how long a paired Mac is looked for when it isn't where it was.
    public init(keys: any KeyMaker, patience: Duration = .seconds(60), finder: any MacFinder = NoFinder(), searchLimit: Duration = .seconds(5)) {
        self.keys = keys
        self.patience = patience
        self.finder = finder
        self.searchLimit = searchLimit
    }

    /// Nil when both sides speak a common version (section 4.4, step 2).
    public static func fault(versions: [Int]) -> ConnectFailure? {
        if versions.contains(version) { return nil }
        return !versions.isEmpty && versions.allSatisfy { $0 > version } ? .appTooOld : .macTooOld
    }

    /// Tries again now what is waiting.
    public func retry() { for connection in opening.withLock({ $0 }) { connection.retry() } }

    /// `store` keeps the Mac. It is called before the login, so that a connection lost in between doesn't lose the pairing.
    public func pair(
        code: PairingCode, name: String, kind: DeviceKind, step: @escaping @Sendable (Step) -> Void = { _ in }, store: @escaping @Sendable (PairedMac) async throws -> Void
    ) async throws(ConnectFailure) -> OpenMac {
        let line = try await open(code.hosts.map { Place(host: $0, port: code.port) }, fingerprint: code.fingerprint, patience: patience, step: step)
        return try await line.closingOnFailure { () async throws(ConnectFailure) in
            let hello = try await line.hello()
            let login = try made { try self.keys.loginKey() }, face = try made { try self.keys.faceKey() }
            let proof = pairingProof(secret: code.secret, pairingBytes(
                line.values, nonce: hello.nonce, key: login.publicKey, faceKey: face?.publicKey, name: name, kind: kind.rawValue
            ))
            var message: [String: JSON] = [
                "t": "pair", "v": .number(Double(Self.version)), "name": .string(name), "kind": .string(kind.rawValue),
                "key": .string(login.publicKey.base64url), "proof": .string(proof.base64url),
            ]
            if let face { message["face_key"] = .string(face.publicKey.base64url) }
            line.connection.send(.object(message))

            var answer = try await line.next(within: Self.answerLimit)
            if case .pairing = answer {
                step(.waitingForAllow(macName: code.name))
                answer = try await line.next(within: Self.allowLimit)
            }
            guard case .paired(let paired) = answer else { throw .fault("\(answer.kind) instead of paired") }
            let mac = PairedMac(
                id: code.mac, name: paired.macName, device: paired.device, fingerprint: code.fingerprint, hosts: code.hosts, port: code.port,
                loginKey: login.stored, faceKey: face?.stored
            )
            do { try await store(mac) } catch { throw .fault("\(error)") }
            return try await self.login(line, mac, key: login, nonce: paired.nonce, resume: nil)
        }
    }

    /// Logs in to a Mac that is paired already.
    public func connect(to mac: PairedMac, resume: Resume?, step: @escaping @Sendable (Step) -> Void = { _ in }) async throws(ConnectFailure) -> OpenMac {
        let key = try made { try keys.loginKey(from: mac.loginKey) }
        let line = try await open(mac.hosts.map { Place(host: $0, port: mac.port) }, findAlso: mac.id, fingerprint: mac.fingerprint, patience: Self.returnPatience, step: step)
        return try await line.closingOnFailure { () async throws(ConnectFailure) in
            try await self.login(line, mac, key: key, nonce: try await line.hello().nonce, resume: resume)
        }
    }

    private func login(_ line: Line, _ mac: PairedMac, key: any DeviceKey, nonce: Data, resume: Resume?) async throws(ConnectFailure) -> OpenMac {
        let signature = try made { try key.sign(loginBytes(line.values, nonce: nonce, device: mac.device)) }
        var message: [String: JSON] = [
            "t": "login", "v": .number(Double(Self.version)), "device": .string(mac.device), "sig": .string(signature.base64url),
        ]
        if let resume { message["resume"] = ["epoch": .string(resume.epoch), "seq": .number(Double(resume.seq))] }
        line.connection.send(.object(message))
        let answer = try await line.next(within: Self.answerLimit)
        guard case .welcome(let welcome) = answer else { throw .fault("\(answer.kind) instead of welcome") }
        var mac = mac
        mac.name = welcome.macName
        // Where it was reached comes first the next time.
        mac.hosts = Array(([line.place.host] + mac.hosts.filter { $0 != line.place.host }).prefix(8))
        mac.port = line.place.port
        return OpenMac(mac: mac, welcome: welcome, values: line.values, events: line.events, send: { line.connection.send($0) }, close: { line.connection.close() })
    }

    private enum News: Sendable { case event(Int, MacConnection.Event), found(Place), again(Int), searchIsOver, timeIsUp }

    /// All addresses at the same time; the first with the right fingerprint wins (section 4.3). A paired Mac is looked for with
    /// Bonjour meanwhile, because its address and its port may be new.
    private func open(_ known: [Place], findAlso mac: String? = nil, fingerprint: Data, patience: Duration, step: @Sendable (Step) -> Void) async throws(ConnectFailure) -> Line {
        let (race, news) = AsyncStream.makeStream(of: News.self)
        var tries: [Try] = [], ends: [MacConnection.End] = [], winner: Int?, searching = mac != nil

        // A connection that is neither open nor waiting has no limit of its own.
        var tasks = [Self.tell(news, .timeIsUp, after: patience + Self.answerLimit)]
        if let mac {
            tasks.append(Task { [finder] in for await place in finder.places(of: mac) { news.yield(.found(place)) } })
            tasks.append(Self.tell(news, .searchIsOver, after: searchLimit))
        }
        defer {
            for task in tasks { task.cancel() }
            for (index, one) in tries.enumerated() where index != winner { one.connection.close() }
            opening.withLock { $0.removeAll { one in tries.contains { $0.connection === one } } }
        }

        func start(_ place: Place, isAnnounced: Bool) {
            guard tries.count < 16, !tries.contains(where: { $0.place == place }) else { return }
            tries.append(connect(place, number: tries.count, isAnnounced: isAnnounced))
        }
        func connect(_ place: Place, number: Int, isAnnounced: Bool, cuts: Int = 0) -> Try {
            let one = Try(place, number: number, isAnnounced: isAnnounced, cuts: cuts, fingerprint: fingerprint, patience: patience) { news.yield(.event($0, $1)) }
            opening.withLock { $0.append(one.connection) }
            one.connection.start()
            return one
        }
        for place in known { start(place, isAnnounced: false) }

        if searching || !tries.isEmpty {
            racing: for await one in race {
                switch one {
                case .event(let index, .ready(let values)):
                    winner = index
                    return Line(connection: tries[index].connection, values: values, events: tries[index].events, place: tries[index].place)
                case .event(_, .waiting(let localNetwork)): step(.waiting(localNetwork: localNetwork))
                case .event(let index, .ended(.cut)) where tries[index].cuts < 3:
                    opening.withLock { $0.removeAll { $0 === tries[index].connection } }
                    tasks.append(Self.tell(news, .again(index), after: .milliseconds(500)))
                case .again(let index): tries[index] = connect(tries[index].place, number: index, isAnnounced: tries[index].isAnnounced, cuts: tries[index].cuts + 1)
                case .event(let index, .ended(let end)):
                    // Anybody can announce the Mac's id. That says nothing about the Mac.
                    let impostor = end == .notTheMac && tries[index].isAnnounced
                    ends.append(impostor ? .closed : end)
                    // Another Mac is at a known address. The right one may still be at another, but it isn't waited for long.
                    if end == .notTheMac, !impostor { tasks.append(Self.tell(news, .timeIsUp, after: .seconds(2))) }
                case .event: break
                case .found(let place): start(place, isAnnounced: true)
                case .searchIsOver: searching = false
                case .timeIsUp: break racing
                }
                if !searching, ends.count == tries.count { break }
            }
        }
        if Task.isCancelled { throw .canceled }
        if ends.contains(.notTheMac) { throw .notTheMac }
        throw ends.contains(.localNetworkDenied) ? .localNetworkDenied : .unreachable
    }

    private static func tell(_ news: AsyncStream<News>.Continuation, _ what: News, after time: Duration) -> Task<Void, any Error> {
        Task {
            try await Task.sleep(for: time)
            news.yield(what)
        }
    }

    fileprivate static func close(_ connections: [MacConnection], after limit: Duration) -> Task<Void, any Error> {
        Task {
            try await Task.sleep(for: limit)
            for connection in connections { connection.close() }
        }
    }
}

/// One address in the race.
private struct Try {
    let place: Place, isAnnounced: Bool, cuts: Int, connection: MacConnection, events: AsyncStream<MacConnection.Event>

    init(_ place: Place, number: Int, isAnnounced: Bool, cuts: Int, fingerprint: Data, patience: Duration, news: @escaping @Sendable (Int, MacConnection.Event) -> Void) {
        let (events, feed) = AsyncStream.makeStream(of: MacConnection.Event.self)
        self.place = place
        self.isAnnounced = isAnnounced
        self.cuts = cuts
        self.events = events
        connection = MacConnection(host: place.host, port: place.port, fingerprint: fingerprint, patience: patience) { event in
            switch event {
            case .ready, .waiting: news(number, event)
            case .ended:
                news(number, event)
                feed.yield(event)
                feed.finish()
            case .message, .binary: feed.yield(event)
            }
        }
    }
}

/// An open connection on which nobody is logged in yet.
private struct Line: Sendable {
    let connection: MacConnection, values: ConnectionValues, events: AsyncStream<MacConnection.Event>, place: Place

    func hello() async throws(ConnectFailure) -> MacMessage.Hello {
        let first = try await next(within: .seconds(5))
        guard case .hello(let hello) = first else { throw .fault("\(first.kind) instead of hello") }
        if let fault = Handshake.fault(versions: hello.versions) { throw fault }
        return hello
    }

    /// The Mac's next message. A goodbye, an end and silence are failures. Kinds that a newer Mac may send are passed over.
    func next(within limit: Duration) async throws(ConnectFailure) -> MacMessage {
        let watch = Handshake.close([connection], after: limit)
        defer { watch.cancel() }
        for await event in events {
            guard case .message(let json) = event else { continue }
            let message: MacMessage
            do { message = try MacMessage(json) } catch {
                switch error {
                case .unknownKind: continue
                case .malformed(let kind): throw .fault("\(kind) was not understood")
                }
            }
            guard case .bye(let bye) = message else { return message }
            throw bye.failure
        }
        throw Task.isCancelled ? .canceled : .unreachable
    }

    func closingOnFailure(_ body: () async throws(ConnectFailure) -> OpenMac) async throws(ConnectFailure) -> OpenMac {
        do { return try await body() } catch {
            connection.close()
            throw error
        }
    }
}

extension MacMessage.Goodbye {
    var failure: ConnectFailure { reason.map { .goodbye($0, retryAfter: retryAfter) } ?? .unknownGoodbye(say: say) }
}

/// Keys and the Keychain have errors of their own. All of them are a fault of this app.
private func made<T>(_ make: () throws -> T) throws(ConnectFailure) -> T {
    do { return try make() } catch { throw .fault("\(error)") }
}
