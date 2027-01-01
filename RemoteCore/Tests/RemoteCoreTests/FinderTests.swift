#if os(macOS)
    import Foundation
    import Network
    import RemoteContract
    import RemoteCore
    import Testing

    /// Says what the test tells it, and then goes on looking.
    private struct FakeFinder: MacFinder {
        var places: [Place] = []
        func places(of mac: String) -> AsyncStream<Place> { AsyncStream { feed in for place in places { feed.yield(place) } } }
    }

    @Suite("Finding a paired Mac again", .timeLimit(.minutes(1))) struct FinderTests {
        private func paired(_ mac: StandIn) async throws -> PairedMac {
            let open = try await Handshake(keys: SoftwareKeys(), patience: .seconds(5)).pair(code: try await mac.code(), name: "Ana", kind: .iphone, store: { _ in })
            open.close()
            return open.mac
        }

        private func handshake(_ places: [Place] = []) -> Handshake {
            Handshake(keys: SoftwareKeys(), patience: .seconds(5), finder: FakeFinder(places: places), searchLimit: .seconds(1))
        }

        @Test func atANewPortAndItIsRemembered() async throws {
            let mac = try StandIn("--allow"), known = try await paired(mac)
            var moved = known
            moved.port = 1
            let open = try await handshake([Place(host: "127.0.0.1", port: known.port)]).connect(to: moved, resume: nil)
            #expect(open.mac.port == known.port && open.mac.hosts.first == "127.0.0.1")
            open.close()
        }

        /// Anybody on the network can announce the Mac's id. The right Mac must still be reached.
        @Test func anImpostorDoesNoHarm() async throws {
            let mac = try StandIn("--allow"), other = try StandIn("--allow"), known = try await paired(mac), impostor = try await other.code()
            var moved = known
            moved.port = 1
            let open = try await handshake([Place(host: "127.0.0.1", port: impostor.port), Place(host: "127.0.0.1", port: known.port)]).connect(to: moved, resume: nil)
            #expect(open.mac.port == known.port)
            open.close()
            await #expect(throws: ConnectFailure.unreachable) { try await handshake([Place(host: "127.0.0.1", port: impostor.port)]).connect(to: moved, resume: nil) }
        }

        @Test func notAnnounced() async throws {
            let mac = try StandIn("--allow")
            var gone = try await paired(mac)
            gone.port = 1
            let time = ContinuousClock.now
            await #expect(throws: ConnectFailure.unreachable) { try await handshake().connect(to: gone, resume: nil) }
            #expect(ContinuousClock.now - time < .seconds(4))
        }

        /// Handoff section 3: 60 seconds are for the first connection, 5 for coming back to a known Mac. With 60, a phone whose
        /// Local Network was turned off in Settings showed nothing but "Connecting". An unknown name waits as that does.
        @Test func aKnownMacIsWaitedForFiveSeconds() async throws {
            let mac = try StandIn("--allow")
            var gone = try await paired(mac)
            gone.hosts = ["nowhere.invalid"]
            let time = ContinuousClock.now
            await #expect(throws: ConnectFailure.unreachable) { try await Handshake(keys: SoftwareKeys(), finder: FakeFinder()).connect(to: gone, resume: nil) }
            #expect(.seconds(4) ..< .seconds(8) ~= ContinuousClock.now - time)
        }

        /// Real Bonjour on this Mac: from the announced name to an address that can be used (kit issue K15).
        @Test func bonjourGivesAnAddress() async throws {
            let id = Data.random(8).base64url, listener = try NWListener(using: .tcp)
            listener.service = .init(name: id, type: bonjourType)
            let ready = AsyncStream<UInt16> { feed in
                listener.stateUpdateHandler = { if case .ready = $0, let port = listener.port { feed.yield(port.rawValue) } }
            }
            listener.newConnectionHandler = { $0.cancel() }
            listener.start(queue: .global())
            defer { listener.cancel() }
            let port = await ready.first { _ in true }
            let place = await BonjourFinder().places(of: id).first { _ in true }
            #expect(place?.port == port && place?.host.isEmpty == false)
        }
    }
#endif
