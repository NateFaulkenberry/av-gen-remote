import Foundation
import RemoteContract
import RemoteCore
import Testing

@Suite("The read-out (handoff 6.3 to 6.5)") struct ReadOutTests {
    private func readOut(_ parts: [String: JSON]) -> ReadOut {
        var state = RemoteState()
        state.join(["t": "state", "seq": 1, "full": true, "parts": .object(parts)])
        return ReadOut(state)
    }

    @Test func everyValue() {
        let now = readOut([
            "app": ["version": "1.2.0", "window": "open"], "project": ["id": "prj_1", "name": "Night Harbor", "scene": "Harbor"], "audio": ["source": "song", "tempo": 118],
            "performance": ["fps": 63.2, "frame_ms": 15.8, "gpu_ms": 6.2, "dropped": 0, "even": 99],
            "transport": ["state": "playing", "at": 83, "clock": 5000, "length": 252, "loop": true],
        ])
        #expect(now.project == "Night Harbor" && now.scene == "Harbor" && now.tempo == 118 && !now.isMinimized)
        #expect(now.performance == .init(framesPerSecond: 63.2, frameTime: 15.8, gpuTime: 6.2, dropped: 0, even: 99))
        #expect(now.transport == .init(state: .playing, at: 83, clock: 5000, length: 252, loops: true))
    }

    @Test func nothingIsMadeUp() {
        #expect(readOut([:]) == ReadOut())
        // A state this app doesn't know is not taken for "stopped".
        #expect(readOut(["transport": ["state": "rewinding", "at": 1, "clock": 1]]).transport == nil)
        #expect(readOut(["performance": [:]]).performance == nil)
    }

    /// The owner's limits (K29): a dropped frame, or less than 95 % even, is a warning. Half a percent isn't rounded up into green.
    @Test(arguments: [(0, 99.0, true, true), (1, 95, false, true), (0, 94.9, true, false), (7, 0, false, false)])
    func whatIsGood(_ dropped: Int, _ even: Double, _ droppedIsGood: Bool, _ evenIsGood: Bool) {
        let all = ReadOut.Performance(framesPerSecond: nil, frameTime: nil, gpuTime: nil, dropped: dropped, even: even)
        #expect(all.droppedIsGood == droppedIsGood && all.evenIsGood == evenIsGood)
    }

    /// The protocol's word is British.
    @Test func minimized() { #expect(readOut(["app": ["version": "1", "window": "minimised"]]).isMinimized) }

    @Test(arguments: [
        ("playing", 83.0, 5000.0, 252.0, true, 7500.0, 85.5), ("paused", 83, 5000, 252, true, 7500, 83), ("stopped", 0, 5000, 252, true, 7500, 0),
        // Past the end: from the beginning again, or it stays at the end.
        ("playing", 250, 5000, 252, true, 10000, 3), ("playing", 250, 5000, 252, false, 10000, 252),
        // The clocks differ a little, so "now" can be just before the song began.
        ("playing", 0, 5000, 252, true, 4900, 0),
    ]) func position(_ state: String, _ at: Double, _ clock: Double, _ length: Double, _ loops: Bool, _ now: Double, _ expected: Double) {
        let transport = readOut(["transport": ["state": .string(state), "at": .number(at), "clock": .number(clock), "length": .number(length), "loop": .bool(loops)]]).transport
        #expect(abs((transport?.position(macClock: now) ?? -1) - expected) < 0.001)
    }

    @Test func withoutALengthItGoesOn() {
        #expect(Transport(state: .playing, at: 10, clock: 0, length: nil, loops: true).position(macClock: 5000) == 15)
        #expect(Transport(state: .playing, at: 10, clock: 0, length: 0, loops: true).position(macClock: 5000) == 15)
    }

    @Test(arguments: [(0.0, "00:00"), (83.9, "01:23"), (252, "04:12"), (3600, "60:00"), (-1, "00:00"), (.nan, "00:00"), (.infinity, "00:00")])
    func clockText(_ seconds: Double, _ text: String) { #expect(Transport.text(seconds) == text) }
}

@Suite("Is the Mac still there (handoff 9)") struct PulseTests {
    private let start = ContinuousClock.now

    @Test func half() {
        var pulse = Pulse(clock: 1000, at: start)
        #expect(pulse.macClock(at: start + .seconds(1)) == 2000)
        let ping = pulse.ping(at: start + .seconds(2))
        // 200 ms there and back, so the Mac's clock was read 100 ms ago.
        pulse.heard(.pong(id: ping["id"]?.string, clock: 3500, busyFor: .zero), at: start + .milliseconds(2200))
        #expect(abs(pulse.macClock(at: start + .milliseconds(2200)) - 3600) < 0.001)
    }

    /// A pong without the id of a ping of ours can't be timed.
    @Test func aStrangePong() {
        var pulse = Pulse(clock: 1000, at: start)
        pulse.heard(.pong(id: "x", clock: 99999, busyFor: .zero), at: start + .seconds(1))
        #expect(pulse.macClock(at: start + .seconds(1)) == 2000)
    }

    @Test func silence() {
        var pulse = Pulse(clock: 0, at: start)
        #expect(!pulse.isLost(at: start + .milliseconds(4999)) && pulse.isLost(at: start + .seconds(5)))
        pulse.heard(nil, at: start + .seconds(4))
        #expect(!pulse.isLost(at: start + .seconds(8)) && pulse.silence(at: start + .seconds(8)) == .seconds(4))
    }

    @Test func busy() {
        var pulse = Pulse(clock: 0, at: start)
        pulse.heard(.pong(id: nil, clock: 1, busyFor: .milliseconds(1000)), at: start)
        #expect(!pulse.isBusy)
        pulse.heard(.pong(id: nil, clock: 1, busyFor: .milliseconds(1001)), at: start)
        #expect(pulse.isBusy)
        pulse.heard(.pong(id: nil, clock: 1, busyFor: .zero), at: start)
        #expect(!pulse.isBusy)
    }
}

@Suite("Meters (handoff 6.5)") struct NeedleTests {
    @Test func upFastAndDownSlowly() {
        var needle = Needle()
        #expect(needle.part == 0)
        needle.move(to: 0, after: .milliseconds(50))
        #expect(needle.part == 1)
        needle.move(to: -90, after: .seconds(1))
        #expect(abs(needle.level + 22) < 0.001 && abs(needle.part - 38.0 / 60) < 0.001)
        needle.move(to: -10, after: .milliseconds(25))
        #expect(needle.level > -22 && needle.level < -10)
        needle.move(to: -90, after: .seconds(60))
        #expect(needle.part == 0)
    }

    @Test func nonsenseIsSilence() {
        var needle = Needle()
        needle.move(to: .nan, after: .seconds(1))
        #expect(needle.part == 0)
        needle.move(to: 40, after: .seconds(1))
        #expect(needle.part == 1)
    }
}

#if os(macOS)
    @Suite("The running position with the stand-in", .timeLimit(.minutes(1))) struct PositionTests {
        /// Handoff section 12, step 4: within 0.15 s.
        @Test func withinATenthAndAHalf() async throws {
            let mac = try StandIn("--allow")
            let open = try await Handshake(keys: SoftwareKeys(), patience: .seconds(5)).pair(code: try await mac.code(), name: "Ana", kind: .iphone, store: { _ in })
            defer { open.close() }
            var pulse = Pulse(clock: open.welcome.clock, at: .now), state = RemoteState(), playing: Transport?, pongs = 0
            try await mac.type("mac play")
            open.send(pulse.ping(at: .now))
            for await event in open.events {
                guard case .message(let json) = event, let message = try? MacMessage(json) else { continue }
                let now = ContinuousClock.now
                if case .pong(_, let clock, _) = message {
                    if pongs > 0 { #expect(abs(pulse.macClock(at: now) - Double(clock)) < 150) }
                    pongs += 1
                    open.send(pulse.ping(at: now))
                }
                pulse.heard(message, at: now)
                guard case .state(let change) = message else { continue }
                state.join(change)
                guard let transport = ReadOut(state).transport else { continue }
                guard transport.state == .playing else { continue }
                // Both while it plays: when paused, the stand-in's "clock" is the moment of sending, not of the pause.
                if let playing, transport.clock - playing.clock > 1000 {
                    #expect(abs(playing.position(macClock: Double(transport.clock)) - transport.at) < 0.15)
                    #expect(pongs > 1)
                    return
                }
                if playing == nil { playing = transport }
            }
            Issue.record("The position never came again")
        }
    }
#endif
