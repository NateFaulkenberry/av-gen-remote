import Foundation
import Network
import RemoteContract
import RemoteCore
import Synchronization
import Testing

@Suite("The device's name (handoff 2.2)") struct DeviceNameTests {
    @Test(arguments: [
        ("  Ana's iPhone \n", "Ana's iPhone"), ("", "iPhone"), (" \n\t ", "iPhone"), ("Stage\nleft\u{7}", "Stageleft"),
        (String(repeating: "a", count: 70), String(repeating: "a", count: 64)), ("Zoë 🎹", "Zoë 🎹"),
    ]) func cleaned(_ typed: String, _ sent: String) { #expect(DeviceKind.iphone.name(typed: typed) == sent) }

    @Test func itCountsScalarsAndKeepsNoSpaceAtTheCut() {
        #expect(DeviceKind.ipad.name(typed: String(repeating: "👩‍👩‍👧‍👦", count: 12)).unicodeScalars.count <= 64)
        #expect(DeviceKind.ipad.name(typed: String(repeating: "a", count: 63) + " b") == String(repeating: "a", count: 63))
        #expect(DeviceKind.ipad.name(typed: "") == "iPad")
    }
}

@Suite("Which side needs an update (handoff 4.4)") struct VersionTests {
    @Test func choice() {
        #expect(Handshake.fault(versions: [1]) == nil)
        #expect(Handshake.fault(versions: [1, 2]) == nil)
        #expect(Handshake.fault(versions: [2, 3]) == .appTooOld)
        #expect(Handshake.fault(versions: [0]) == .macTooOld)
        #expect(Handshake.fault(versions: []) == .macTooOld)
    }
}

#if os(macOS)
    @Suite("Pairing and login with the stand-in", .timeLimit(.minutes(1))) struct PairingTests {
        let handshake = Handshake(keys: SoftwareKeys(), patience: .seconds(5))

        private func pair(_ code: PairingCode, step: @escaping @Sendable (Handshake.Step) -> Void = { _ in }) async throws(ConnectFailure) -> OpenMac {
            try await handshake.pair(code: code, name: "Ana's iPhone", kind: .iphone, step: step, store: { _ in })
        }

        @Test func itIsStoredBeforeTheLogin() async throws {
            struct Full: Error {}
            let mac = try StandIn("--allow"), code = try await mac.code(), stored = Mutex<PairedMac?>(nil)
            await #expect(throws: ConnectFailure.fault("Full()")) {
                try await handshake.pair(code: code, name: "Ana's iPhone", kind: .iphone) { kept in
                    stored.withLock { $0 = kept }
                    throw Full()
                }
            }
            // The pairing is good although the connection ended before the login.
            let kept = try #require(stored.withLock { $0 })
            try await handshake.connect(to: kept, resume: nil).close()
        }

        @Test func anotherMacIsNotWaitedForLong() async throws {
            let mac = try StandIn("--allow"); var code = try await mac.code()
            code.fingerprint = Data(repeating: 7, count: 32)
            code.hosts.append("192.0.2.10")
            let patient = Handshake(keys: SoftwareKeys(), patience: .seconds(50)), wrong = code
            let time = await ContinuousClock().measure {
                await #expect(throws: ConnectFailure.notTheMac) { try await patient.pair(code: wrong, name: "a", kind: .ipad, store: { _ in }) }
            }
            #expect(time < .seconds(10))
        }

        @Test func pairsAfterAllowAndIsLoggedIn() async throws {
            let mac = try StandIn(), code = try await mac.code(), steps = Mutex<[Handshake.Step]>([])
            async let opened = pair(code) { step in steps.withLock { $0.append(step) } }
            _ = try await mac.line("ASK Ana's iPhone")
            try await mac.type("allow")
            let open = try await opened
            #expect(steps.withLock { $0 } == [.waitingForAllow(macName: "Studio Mac")])
            #expect(open.welcome.permissions == [.watch, .control])
            #expect(open.welcome.deviceName == "Ana's iPhone")
            #expect(open.mac.id == code.mac && open.mac.fingerprint == code.fingerprint && open.mac.name == "Studio Mac")
            open.close()
        }

        @Test func whatIsKeptHasNoSecret() async throws {
            let mac = try StandIn("--allow"), code = try await mac.code(), open = try await pair(code)
            let kept = String(decoding: try JSONEncoder().encode(open.mac), as: UTF8.self)
            #expect(!kept.contains(code.secret.base64url) && !kept.contains(code.secret.base64EncodedString()))
            open.close()
        }

        /// Until version 0.1 a Face ID key was kept as well.
        @Test func aMacThatAnOlderVersionKept() async throws {
            let mac = try StandIn("--allow"), first = try await pair(try await mac.code())
            first.close()
            var kept = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(first.mac)) as? [String: Any])
            #expect(kept["faceKey"] == nil)
            kept["faceKey"] = Data(count: 32).base64EncodedString()
            let read = try JSONDecoder().decode(PairedMac.self, from: JSONSerialization.data(withJSONObject: kept))
            #expect(read == first.mac)
            try await handshake.connect(to: read, resume: nil).close()
        }

        @Test func comesBackWithTheKeptKey() async throws {
            let mac = try StandIn("--allow"), first = try await pair(try await mac.code())
            first.close()
            let again = try await handshake.connect(to: first.mac, resume: nil)
            #expect(!again.welcome.resumed && again.welcome.epoch == first.welcome.epoch)
            let seq = again.welcome.seq
            again.close()
            #expect(try await handshake.connect(to: first.mac, resume: .init(epoch: first.welcome.epoch, seq: seq)).welcome.resumed)
        }

        @Test func anotherFingerprintSendsNothing() async throws {
            let mac = try StandIn("--allow"); var code = try await mac.code()
            code.fingerprint = Data(repeating: 7, count: 32)
            await #expect(throws: ConnectFailure.notTheMac) { try await pair(code) }
            try await mac.type("help")
            #expect(try await mac.line("").hasPrefix("allow | deny")) // no ASK, LOGIN or BYE before it
        }

        @Test func theRightAddressWinsOverDeadOnes() async throws {
            let mac = try StandIn("--allow"); var code = try await mac.code()
            code.hosts = ["::1", "192.0.2.10"] + code.hosts
            try await pair(code).close()
        }

        /// On a slow machine or a weak network the Mac gives up on a handshake that takes too long. The next one may be quick.
        @Test(arguments: [true, false]) func aHandshakeThatIsCut(_ rudely: Bool) async throws {
            let mac = try StandIn("--allow"); var code = try await mac.code()
            let relay = try Relay(to: code.port, cutting: 2, rudely: rudely)
            code.port = try await relay.start()
            let open = try await pair(code)
            #expect(relay.count == 3 && open.welcome.permissions == [.watch, .control])
            open.close()
        }

        /// It isn't tried for ever, nor as fast as it can.
        @Test func everyHandshakeIsCut() async throws {
            let mac = try StandIn("--allow"); var code = try await mac.code()
            let relay = try Relay(to: code.port, cutting: .max, rudely: true)
            code.port = try await relay.start()
            await #expect(throws: ConnectFailure.unreachable) { try await pair(code) }
            #expect(relay.count == 4)
        }

        @Test func nobodyThere() async throws {
            let code = PairingCode(fingerprint: Data(count: 32), secret: Data(count: 16), mac: "k2YP3NRzQgk", name: "Studio Mac", port: 1, hosts: ["127.0.0.1"])
            await #expect(throws: ConnectFailure.unreachable) { try await pair(code) }
        }

        @Test func aCodeWithoutAnAddress() async throws {
            let code = PairingCode(fingerprint: Data(count: 32), secret: Data(count: 16), mac: "k2YP3NRzQgk", name: "Studio Mac", port: 1, hosts: [])
            await #expect(throws: ConnectFailure.unreachable) { try await pair(code) }
        }

        @Test func deniedAtTheMac() async throws {
            let mac = try StandIn(), code = try await mac.code()
            async let opened = pair(code)
            _ = try await mac.line("ASK ")
            try await mac.type("deny")
            do { _ = try await opened; Issue.record("It was denied") } catch { #expect(error as? ConnectFailure == .goodbye(.notAllowed, retryAfter: nil)) }
        }

        @Test func aUsedCode() async throws {
            let mac = try StandIn("--allow"), code = try await mac.code()
            try await pair(code).close()
            await #expect(throws: ConnectFailure.goodbye(.codeOver, retryAfter: nil)) { try await pair(code) }
        }

        @Test func removedAtTheMac() async throws {
            let mac = try StandIn("--allow"), open = try await pair(try await mac.code())
            open.close()
            try await mac.type("remove")
            _ = try await mac.line("OK remove")
            await #expect(throws: ConnectFailure.goodbye(.unknownDevice, retryAfter: nil)) { try await handshake.connect(to: open.mac, resume: nil) }
        }

        @Test func cancelStopsAtOnce() async throws {
            let mac = try StandIn(), code = try await mac.code()
            let task = Task { try await pair(code) }
            _ = try await mac.line("ASK ")
            task.cancel()
            await #expect(throws: ConnectFailure.canceled) { try await task.value }
        }
    }

    /// Stands between the app and the stand-in, and cuts the first connections in the middle of the TLS handshake.
    private final class Relay: Sendable {
        private let listener: NWListener, queue = DispatchQueue(label: "relay"), made = Mutex(0), lines = Mutex<[NWConnection]>([])
        var count: Int { made.withLock { $0 } }

        /// `rudely`: with a reset, not with a proper end.
        init(to port: UInt16, cutting: Int, rudely: Bool) throws {
            listener = try NWListener(using: .tcp)
            listener.newConnectionHandler = { [weak self] app in
                guard let self else { return }
                let number = made.withLock { $0 += 1; return $0 }
                lines.withLock { $0.append(app) }
                app.start(queue: queue)
                if number <= cutting {
                    // Its first words are there, and no answer comes.
                    app.receive(minimumIncompleteLength: 1, maximumLength: 65536) { _, _, _, _ in if rudely { app.forceCancel() } else { app.cancel() } }
                    return
                }
                let mac = NWConnection(host: "127.0.0.1", port: .init(rawValue: port) ?? .any, using: .tcp)
                lines.withLock { $0.append(mac) }
                mac.start(queue: queue)
                Self.pass(app, mac)
                Self.pass(mac, app)
            }
        }

        deinit {
            listener.cancel()
            for line in lines.withLock({ $0 }) { line.cancel() }
        }

        func start() async throws -> UInt16 {
            listener.start(queue: queue)
            for _ in 0 ..< 100 {
                if let port = listener.port, port != .any { return port.rawValue }
                try await Task.sleep(for: .milliseconds(20))
            }
            throw CancellationError()
        }

        private static func pass(_ from: NWConnection, _ to: NWConnection) {
            from.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isOver, error in
                if let data { to.send(content: data, completion: .contentProcessed { _ in }) }
                if isOver || error != nil { to.cancel(); return }
                pass(from, to)
            }
        }
    }
#endif
