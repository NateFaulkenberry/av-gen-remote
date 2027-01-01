import Foundation
import Observation
import RemoteContract

/// What opens a connection to a Mac. `Handshake`, or a fake in a test.
public protocol Opener: Sendable {
    func pair(
        code: PairingCode, name: String, kind: DeviceKind, step: @escaping @Sendable (Handshake.Step) -> Void,
        store: @escaping @Sendable (PairedMac) async throws -> Void
    ) async throws(ConnectFailure) -> OpenMac
    func connect(to mac: PairedMac, resume: Handshake.Resume?, step: @escaping @Sendable (Handshake.Step) -> Void) async throws(ConnectFailure) -> OpenMac
    func retry()
}

extension Handshake: Opener {}

public enum CameraAccess: Sendable { case notAsked, allowed, refused }

public protocol Camera: Sendable {
    var access: CameraAccess { get }
    /// Asks the person. True when the camera may be used.
    func ask() async -> Bool
}

/// From "No Mac yet" to an open connection (handoff sections 2.2 to 2.4, 3 and 4).
@MainActor @Observable public final class MacsModel {
    public enum Page: Equatable, Sendable {
        /// "No Mac yet".
        case start
        case list, naming, scanning
        case connecting(String), waitingForAllow(String)
        /// `until`: the button can't be used before this.
        case failed(Failure, until: Date?)
        case open
    }

    /// How the code comes in.
    public enum Way: Sendable { case camera, clipboard }

    private enum Target {
        case code(PairingCode), mac(PairedMac)
        var name: String {
            switch self {
            case .code(let code): code.name
            case .mac(let mac): mac.name
            }
        }
    }

    public let kind: DeviceKind
    public private(set) var page = Page.start
    /// The last used one first.
    public private(set) var macs: [PairedMac] = []
    /// The Mac with an open connection. It stays while the list is shown.
    public private(set) var current: OpenMac?
    public private(set) var state = RemoteState()
    /// What stands in the name field.
    public var typedName = ""
    /// The connection can't be made yet, perhaps because the Local Network question is on the screen.
    public private(set) var isWaiting = false

    private let opener: any Opener
    private let vault: any Vault
    private let camera: any Camera
    private let clipboard: @MainActor () -> String?
    private let sleep: @Sendable (Duration) async throws -> Void
    private let now: @Sendable () -> Date

    private var name: String?
    private var way = Way.camera
    private var target: Target?
    /// Counts the attempts, so that news of an old one is not taken for news of this one.
    private var attemptNumber = 0
    private var attempt: Task<Void, Never>?
    private var grace: Task<Void, Never>?
    private var session: Task<Void, Never>?
    private var ping: Task<Void, Never>?
    private var hasRetried = false
    private var returnsWhenActive = false
    private var isActive = false
    /// Runs while Local Network is refused and the app is active all the same.
    private var unasked: Task<Void, Never>?

    public init(
        kind: DeviceKind, opener: any Opener, vault: any Vault, camera: any Camera, clipboard: @escaping @MainActor () -> String?,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }, now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.kind = kind
        self.opener = opener
        self.vault = vault
        self.camera = camera
        self.clipboard = clipboard
        self.sleep = sleep
        self.now = now
    }

    /// The Mac of the last attempt, for the title of a failure screen.
    public var targetName: String? { target.map(\.name) }

    public var failure: Failure? { if case .failed(let failure, _) = page { failure } else { nil } }

    // MARK: What the person does

    /// When the app starts: to the Mac that was used last.
    public func start() {
        do { try load() } catch { return fail(.connecting(.fault("\(error)"))) }
        if let last = macs.first { go(to: .mac(last)) } else { page = .start }
    }

    /// The name is asked for first, so that the code's two minutes don't run while it is typed.
    public func add(by way: Way) {
        self.way = way
        typedName = name ?? kind.name(typed: "")
        page = .naming
    }

    public func nameGiven() {
        let new = kind.name(typed: typedName)
        name = new
        typedName = new
        do { try save() } catch { return fail(.connecting(.fault("\(error)"))) }
        switch way {
        case .camera: scan()
        case .clipboard: paste()
        }
    }

    public func scan() {
        switch camera.access {
        case .allowed: page = .scanning
        case .refused: fail(.cameraRefused)
        case .notAsked:
            Task {
                if await camera.ask() { page = .scanning } else { fail(.cameraRefused) }
            }
        }
    }

    public func paste() {
        if let text = clipboard() { read(text) } else { fail(.pasteRefused) }
    }

    /// Text from the camera or the clipboard.
    public func read(_ text: String) {
        do { go(to: .code(try PairingCode(text: text))) } catch {
            fail((error as? PairingCode.Fault) == .otherVersion ? .codeOfAnotherVersion : .notOurCode)
        }
    }

    public func press(_ button: Failure.Button) {
        switch button {
        case .scanNew, .scanAgain: scan()
        // Without a target it was the Keychain that failed.
        case .tryAgain, .connect: if let target { go(to: target) } else { start() }
        // The screen opens Settings; `becameActive` goes on afterward.
        case .openSettings: break
        }
    }

    public func cancel() {
        stopAttempt()
        home()
    }

    public func showList() { page = .list }

    public func choose(_ mac: PairedMac) {
        if current?.mac.id == mac.id { page = .open } else { go(to: .mac(mac)) }
    }

    /// The Mac still has to remove this device itself.
    public func forget(_ mac: PairedMac) {
        if current?.mac.id == mac.id { closeCurrent() }
        macs.removeAll { $0.id == mac.id }
        do { try save() } catch { return fail(.connecting(.fault("\(error)"))) }
        home()
    }

    // MARK: What the app does

    /// Also while a question of the system is on the screen.
    public func becameInactive() {
        isActive = false
        unasked?.cancel()
    }

    public func becameActive() {
        isActive = true
        defer { returnsWhenActive = false }
        switch page {
        case .connecting where isWaiting:
            hasRetried = true
            opener.retry()
            let number = attemptNumber
            grace?.cancel()
            grace = Task { [sleep] in
                try? await sleep(.seconds(2))
                if !Task.isCancelled, number == attemptNumber, isWaiting { refuseLocalNetwork() }
            }
        case .failed(let failure, _) where failure.problem == .connecting(.localNetworkDenied):
            if let target { go(to: target, quietly: true) }
        case .failed(let failure, _) where failure.problem == .cameraRefused:
            if camera.access == .allowed { page = .scanning }
        default:
            if returnsWhenActive, let target { go(to: target) }
        }
    }

    /// The connection is closed in the background and opened again after it (section 9).
    public func wentToBackground() {
        guard let current else { return }
        target = .mac(current.mac)
        returnsWhenActive = page == .open
        closeCurrent()
    }

    // MARK: The way to the Mac

    /// Quietly: the failure stays on the screen until it is known that it is over.
    private func go(to target: Target, quietly: Bool = false, again: Bool = false) {
        stopAttempt()
        closeCurrent()
        self.target = target
        hasRetried = quietly
        if !quietly { page = .connecting(target.name) }
        let number = attemptNumber, name = name ?? kind.name(typed: "")
        let step: @Sendable (Handshake.Step) -> Void = { [weak self] step in Task { @MainActor in self?.take(step, number) } }
        attempt = Task { [weak self, opener, kind] in
            let result: Result<OpenMac, ConnectFailure>
            do throws(ConnectFailure) {
                switch target {
                case .mac(let mac): result = .success(try await opener.connect(to: mac, resume: nil, step: step))
                case .code(let code):
                    result = .success(try await opener.pair(code: code, name: name, kind: kind, step: step) { [weak self] mac in try await self?.keep(mac) })
                }
            } catch { result = .failure(error) }
            guard let self, number == attemptNumber else {
                try? result.get().close()
                return
            }
            stopAttempt()
            switch result {
            case .success(let open): opened(open)
            case .failure(let failure):
                drop(after: failure)
                if !again, failure.hasNoScreen { go(to: self.target ?? target, again: true) } else { fail(.connecting(failure)) }
            }
        }
    }

    private func take(_ step: Handshake.Step, _ number: Int) {
        guard number == attemptNumber else { return }
        switch step {
        case .waiting(let localNetwork):
            // The person has answered already, and the system still says no.
            if localNetwork, hasRetried { return refuseLocalNetwork() }
            isWaiting = true
            if localNetwork, isActive, unasked == nil { giveUpUnlessAsked() }
        case .waitingForAllow(let name):
            isWaiting = false
            page = .waitingForAllow(name)
        }
    }

    /// Refused at once, and no question came: it was answered with no earlier, and the system won't ask again (K28).
    private func giveUpUnlessAsked() {
        unasked = Task { [sleep] in
            try? await sleep(.seconds(5))
            if !Task.isCancelled, isWaiting { refuseLocalNetwork() }
        }
    }

    private func refuseLocalNetwork() {
        stopAttempt()
        fail(.connecting(.localNetworkDenied))
    }

    private func opened(_ open: OpenMac) {
        var mac = open.mac
        mac.lastUsed = now()
        // The connection is good even if the date can't be kept.
        try? keep(mac)
        current = open
        state = RemoteState()
        page = .open
        ping = Task { [sleep] in
            while !Task.isCancelled {
                do { try await sleep(.seconds(2)) } catch { return }
                open.send(["t": "ping"])
            }
        }
        session = Task { [weak self] in
            var end = ConnectFailure.unreachable
            reading: for await event in open.events {
                guard case .message(let json) = event, let message = try? MacMessage(json) else { continue }
                switch message {
                case .state(let change): self?.state.join(change)
                case .bye(let bye):
                    end = bye.failure
                    break reading
                default: break
                }
            }
            if !Task.isCancelled { self?.lost(end) }
        }
    }

    /// The open connection is over.
    private func lost(_ end: ConnectFailure) {
        let wasShown = page == .open
        closeCurrent()
        drop(after: end)
        guard wasShown else { return }
        // Once by itself; the whole of section 9 comes with "Coming back" (section 12, step 7).
        if let target, end == .unreachable || end.hasNoScreen { go(to: target, again: true) } else { fail(.connecting(end)) }
    }

    /// After these the Mac doesn't know this device any more.
    private func drop(after failure: ConnectFailure) {
        switch failure {
        case .goodbye(.removed, _), .goodbye(.unknownDevice, _): break
        default: return
        }
        guard case .mac(let mac) = target else { return }
        macs.removeAll { $0.id == mac.id }
        try? save()
    }

    private func fail(_ problem: Problem) {
        let isPaired = if case .mac = target { true } else { false }
        let failure = Failure(problem, mac: target?.name ?? "", kind: kind, isPaired: isPaired)
        page = .failed(failure, until: failure.wait.map { now().addingTimeInterval($0 / .seconds(1)) })
    }

    private func home() { page = macs.isEmpty ? .start : .list }

    private func stopAttempt() {
        attemptNumber += 1
        attempt?.cancel()
        grace?.cancel()
        unasked?.cancel()
        unasked = nil
        isWaiting = false
    }

    private func closeCurrent() {
        session?.cancel()
        ping?.cancel()
        current?.close()
        current = nil
    }

    // MARK: What is kept

    private func load() throws {
        let kept = try vault.load()
        name = kept.name
        macs = kept.macs
        sort()
    }

    /// A Mac that is paired again takes the place of the old one. From now on the code is used up, so a new try logs in.
    private func keep(_ mac: PairedMac) throws {
        macs.removeAll { $0.id == mac.id }
        macs.append(mac)
        sort()
        target = .mac(mac)
        try save()
    }

    private func save() throws { try vault.save(Kept(name: name, macs: macs)) }
    private func sort() { macs.sort { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) } }
}

private extension ConnectFailure {
    /// Connect again and show nothing but that (section 2.3).
    var hasNoScreen: Bool {
        switch self {
        case .goodbye(.tooSlow, _), .goodbye(.linkSlow, _), .goodbye(.quiet, _): true
        default: false
        }
    }
}
