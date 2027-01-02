import Foundation
import Observation
import os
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

    /// Whether the values on the screen are the Mac's own of this moment. Only `live` may look live (handoff section 11, 5).
    public enum Liveness: Sendable { case live, busy, lost }
    /// The Mac that the open page is about, also while it is being reached again.
    public struct Shown: Equatable, Sendable {
        public let name: String, link: LinkKind?
        public init(name: String, link: LinkKind?) { self.name = name; self.link = link }
    }

    public struct Meter: Equatable, Sendable {
        public fileprivate(set) var level = Needle()
        /// Where the thin line stands, 0 to 1.
        public fileprivate(set) var peak = 0.0
    }

    public private(set) var liveness = Liveness.live
    public private(set) var shown: Shown?
    public private(set) var readOut = ReadOut()
    public private(set) var meters: [Meter] = []
    /// What the Mac said to the last command, for a few seconds.
    public private(set) var said: String?
    /// A cue that waits for the person, because the open project has unsaved changes.
    public struct UnsavedQuestion: Equatable, Sendable {
        public let open: String, next: String
        fileprivate let project: String?, cue: Command
    }

    public private(set) var unsavedQuestion: UnsavedQuestion?

    /// The sheet "Start show".
    public struct ShowStart: Equatable, Sendable {
        /// Nil while the Mac looks.
        public fileprivate(set) var check: ShowCheck?
        /// Why it didn't start, in the Mac's words.
        public fileprivate(set) var why: String?
        /// "Save Night Harbor first".
        public var savesFirst = true
        /// The hold is over, and the Mac hasn't answered yet.
        public fileprivate(set) var isStarting = false
        fileprivate var usesSong = false

        public var offersSaving: Bool { check.map { $0.isUnsaved && $0.canSave } ?? false }
        public var isSaving: Bool { isStarting && offersSaving && savesFirst }
    }

    public var showStart: ShowStart?
    private var refresh: Task<Void, Never>?
    private var desk = Desk()
    /// Who waits for the answer to a command, by its id.
    private var askers: [String: CheckedContinuation<Answer, Never>] = [:]

    /// Writing to the orchestrator, and the messages of other programs.
    @ObservationIgnored public private(set) lazy var writing = Writing(self, sleep: sleep)
    @ObservationIgnored public private(set) lazy var door = Door(self)

    private let opener: any Opener
    private let vault: any Vault
    private let camera: any Camera
    private let face: any FaceSigner
    private let clipboard: @MainActor () -> String?
    private let sleep: @Sendable (Duration) async throws -> Void
    private let now: @Sendable () -> Date
    private let moment: @Sendable () -> Pulse.Moment

    private var name: String?
    private var way = Way.camera
    private var target: Target?
    /// Counts the attempts, so that news of an old one is not taken for news of this one.
    private var attemptNumber = 0
    private var attempt: Task<Void, Never>?
    private var grace: Task<Void, Never>?
    private var session: Task<Void, Never>?
    private var ping: Task<Void, Never>?
    private var pulse: Pulse?
    private var nextMove: Task<Void, Never>?
    private var saying: Task<Void, Never>?
    /// False after a login until the whole state is there. Until then the screen shows old values.
    private var hasState = false
    private var wantsMeters = false
    /// The app was left. What was written isn't shown again before the Mac has opened it anew.
    private var hidesWriting = false
    private var lastMeters: Pulse.Moment?
    private var hasRetried = false
    /// How often the lost Mac has been tried since it was last heard, and when the last time was.
    private var tries = 0
    private var lastTry: Pulse.Moment?
    private var nextTry: Task<Void, Never>?
    /// The open page is there with old values, and its Mac is being reached again.
    private var isReturning = false
    /// What `state` belongs to.
    private var origin: (mac: String, epoch: String)?
    private var returnsWhenActive = false
    private var isActive = false
    /// Runs while Local Network is refused and the app is active all the same.
    private var unasked: Task<Void, Never>?

    public init(
        kind: DeviceKind, opener: any Opener, vault: any Vault, camera: any Camera, face: any FaceSigner, clipboard: @escaping @MainActor () -> String?,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }, now: @escaping @Sendable () -> Date = { Date() },
        moment: @escaping @Sendable () -> Pulse.Moment = { .now }
    ) {
        self.kind = kind
        self.opener = opener
        self.vault = vault
        self.camera = camera
        self.face = face
        self.clipboard = clipboard
        self.sleep = sleep
        self.now = now
        self.moment = moment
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
        if isReturning { stopAttempt() }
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

    public func showList() {
        letGo()
        page = .list
    }

    public func choose(_ mac: PairedMac) {
        if current?.mac.id == mac.id || isReturning(to: mac) { page = .open } else { go(to: .mac(mac)) }
    }

    /// The Mac still has to remove this device itself.
    public func forget(_ mac: PairedMac) {
        if current?.mac.id == mac.id { closeCurrent() }
        // Otherwise a login that succeeds would keep it again.
        if isReturning(to: mac) { stopAttempt() }
        macs.removeAll { $0.id == mac.id }
        do { try save() } catch { return fail(.connecting(.fault("\(error)"))) }
        home()
    }

    // MARK: What the Show page asks

    /// Meters are only asked for while they are on the screen.
    public func showMeters(_ shows: Bool) {
        guard shows != wantsMeters else { return }
        wantsMeters = shows
        lastMeters = nil
        meters = []
        choose(meters: shows)
    }

    /// Seconds into the song. It stands still when the Mac is gone.
    public func position(at now: Pulse.Moment) -> Double? {
        guard let pulse, let transport = readOut.transport else { return nil }
        if let song = desk.song { return song }
        return transport.position(macClock: pulse.macClock(at: liveness == .lost ? pulse.lastHeard : now))
    }

    /// Since the Mac was last heard.
    public func silence(at now: Pulse.Moment) -> Duration { pulse?.silence(at: now) ?? .zero }

    // MARK: Controls and transport (sections 7.1 and 7.2)

    /// Whether the controls, states and presets do anything now.
    public var isUsable: Bool {
        current != nil && liveness == .live && readOut.can?.contains(.control) == true && readOut.wait == nil && readOut.loading == nil
    }

    /// The engine stands still while the window is minimized.
    public var transportIsUsable: Bool { isUsable && !readOut.isMinimized && readOut.transport != nil }

    /// The finger's value as long as the Mac doesn't have it yet, otherwise the Mac's.
    public func value(of control: Control) -> Double { desk.value(of: control.id) ?? control.value }

    /// A slider under the finger. `endMove` when it lifts.
    public func move(_ control: String, to value: Double) {
        guard isUsable, readOut.controls.contains(where: { $0.id == control && $0.isFree }) else { return }
        desk.move(control, to: value)
        sendMoves()
    }

    public func endMove(_ control: String) {
        desk.endMove(control)
        sendMoves()
    }

    /// A switch or a choice.
    public func set(_ control: String, to value: Double) {
        move(control, to: value)
        endMove(control)
    }

    public func press(_ control: String) {
        guard isUsable, !desk.held.contains(control) else { return }
        send(.press(control: control))
    }

    public func isHeld(_ control: String) -> Bool { desk.held.contains(control) }

    /// Always sent when it was pressed, whatever has changed since.
    public func release(_ control: String) {
        if desk.held.contains(control) { send(.release(control: control)) }
    }

    public func play() { if transportIsUsable { send(.play) } }
    public func pause() { if transportIsUsable { send(.pause) } }
    public func stop() { if transportIsUsable { send(.stop) } }

    /// The position under the finger. It is sent once, by `endMoveSong`.
    public func moveSong(to seconds: Double) {
        guard transportIsUsable, let length = readOut.transport?.length else { return }
        desk.moveSong(to: min(max(0, seconds), length))
    }

    public func endMoveSong() {
        if let seconds = desk.endMoveSong() { send(.seek(to: seconds)) }
    }

    public func go(toState id: String) { if isUsable { send(.goToState(id)) } }
    public func recall(preset id: String) { if isUsable { send(.recallPreset(id)) } }

    // MARK: The set list (section 7.4)

    /// Unsaved changes can't be saved during a show, so no other project can be opened.
    public var setListWaitsForTheShow: Bool { readOut.isShowOn && readOut.isUnsaved }

    public func canCue(_ entry: ReadOut.Entry) -> Bool { isUsable && !setListWaitsForTheShow && !entry.isMissing && entry.id != readOut.openEntry }
    public var canCueNext: Bool { neighbor(1).map(canCue) ?? false }
    public var canCuePrevious: Bool { neighbor(-1).map(canCue) ?? false }
    /// Also while everything else waits for the loading.
    public var canCancelOpening: Bool { current != nil && liveness == .live && readOut.can?.contains(.control) == true && readOut.loading != nil }

    public func cue(_ id: String) { if readOut.setList.contains(where: { $0.id == id && canCue($0) }) { send(.cue(project: id)) } }
    public func cueNext() { if canCueNext { send(.cueNext()) } }
    public func cuePrevious() { if canCuePrevious { send(.cuePrevious()) } }
    public func cancelOpening() { if canCancelOpening { send(.cancelOpening) } }

    /// "Save and switch": the same cue again, as a new command.
    public func saveAndSwitch() {
        guard let question = unsavedQuestion else { return }
        unsavedQuestion = nil
        guard isUsable else { return }
        switch question.cue {
        case .cue(let id, _): send(.cue(project: id, saving: true))
        case .cueNext: send(.cueNext(saving: true))
        case .cuePrevious: send(.cuePrevious(saving: true))
        default: break
        }
    }

    public func keepOpen() { unsavedQuestion = nil }

    private func neighbor(_ step: Int) -> ReadOut.Entry? {
        guard let index = readOut.setList.firstIndex(where: { $0.id == readOut.openEntry }), readOut.setList.indices.contains(index + step) else { return nil }
        return readOut.setList[index + step]
    }

    private func ask(about cue: Command) {
        let next: ReadOut.Entry? = switch cue {
        case .cue(let id, _): readOut.setList.first { $0.id == id }
        case .cueNext: neighbor(1)
        case .cuePrevious: neighbor(-1)
        default: nil
        }
        guard let next else { return }
        unsavedQuestion = UnsavedQuestion(open: readOut.project ?? "The open project", next: next.name, project: readOut.openEntry, cue: cue)
    }

    // MARK: Show and projection (sections 2.1 and 7.5). The holds are the screen's job.

    private var mayRunTheShow: Bool { current != nil && liveness == .live && readOut.can?.contains(.show) == true }
    public var canOpenShowStart: Bool { mayRunTheShow && !readOut.isShowOn && !readOut.isMinimized && readOut.loading == nil }
    public var canStopShow: Bool { mayRunTheShow && readOut.isShowOn }
    public var canStartProjection: Bool { mayRunTheShow && readOut.loading == nil && readOut.projection.map { !$0.isOn && $0.isFound } ?? false }
    public var canStopProjection: Bool { mayRunTheShow && readOut.projection?.isOn == true }

    public func startProjection() { if canStartProjection { send(.startProjection) } }
    public func stopProjection() { if canStopProjection { send(.stopProjection) } }
    public func stopShow() { if canStopShow { send(.stopShow) } }

    /// Seconds since the show began. It stands still when the Mac is gone.
    public func showTime(at now: Pulse.Moment) -> Double? {
        guard let pulse, readOut.isShowOn, let since = readOut.showSince else { return nil }
        return max(0, (pulse.macClock(at: liveness == .lost ? pulse.lastHeard : now) - Double(since)) / 1000)
    }

    public func openShowStart() {
        guard canOpenShowStart else { return }
        showStart = ShowStart()
        look()
    }

    /// Instead of an input that isn't open.
    public func useTheSong() {
        showStart?.usesSong = true
        look()
    }

    public func closeShowStart() {
        refresh?.cancel()
        showStart = nil
    }

    /// Asks the Mac what is ready. Each answer has a ticket of its own.
    public func look() {
        refresh?.cancel()
        guard let start = showStart, !start.isStarting, current != nil else { return }
        send(.prepareShow(sound: start.usesSong ? .song : nil))
    }

    public func startShow() {
        guard let start = showStart, let check = start.check, check.isReady, !start.isStarting, canOpenShowStart else { return }
        refresh?.cancel()
        showStart?.isStarting = true
        showStart?.why = nil
        send(.startShow(ticket: check.ticket, save: check.isUnsaved ? start.offersSaving && start.savesFirst : nil))
    }

    private func looked(_ check: ShowCheck?) {
        guard let start = showStart, !start.isStarting else { return }
        showStart?.check = check
        guard let check else { return }
        // Before the ticket is over, so that the sheet never shows one that is, and a hold that began just before still ends in time.
        refresh = Task { [weak self, sleep] in
            try? await sleep(max(.seconds(1), check.goodFor - .milliseconds(2500)))
            guard !Task.isCancelled, let self else { return }
            look()
        }
    }

    /// No show is running then. Every start uses up its ticket, so the Mac looks again, and what has changed is there to read.
    private func showRefused(_ command: Command, _ no: MacMessage.Refusal) {
        if no.reason == .showOn || no.reason == .notAllowed { return closeShowStart() }
        showStart?.check = nil
        switch command {
        case .startShow:
            showStart?.isStarting = false
            switch no.reason {
            case .changed, .notReady, .ticketOver, .unsaved, .minimized, .loading, .agentWorking, .takePlaying: break
            default: showStart?.why = no.say
            }
            look()
        default: showStart?.why = no.say
        }
    }

    private func send(_ command: Command) {
        guard let current else { return }
        said = nil
        current.send(desk.request(command, seen: state.seq, at: moment()))
    }

    /// The newest value of each slider, and not more of them than the Mac takes.
    private func sendMoves() {
        guard let current else { return }
        while let message = desk.nextMove(at: moment(), seen: state.seq) { current.send(message) }
        guard nextMove == nil, let wait = desk.wait(at: moment()) else { return }
        nextMove = Task { [weak self, sleep] in
            try? await sleep(wait)
            guard !Task.isCancelled else { return }
            self?.nextMove = nil
            self?.sendMoves()
        }
    }

    /// Buttons go up and sliders are let go.
    private func letGo() {
        for control in desk.held { release(control) }
        desk.dropAll()
    }

    /// For a few seconds, long enough to read one sentence.
    private func say(_ sentence: String) {
        said = sentence
        saying?.cancel()
        saying = Task { [weak self, sleep] in
            try? await sleep(.seconds(4))
            if !Task.isCancelled { self?.said = nil }
        }
    }

    // MARK: Writing and approving (sections 7.6 and 7.7)

    public var canLook: Bool { face.isAvailable }
    public var biometry: Biometry { face.biometry }

    /// Seconds until writing locks itself. Nil while it is locked.
    public func writingTimeLeft(at now: Pulse.Moment) -> Double? {
        guard let pulse, !hidesWriting, readOut.conversation != nil, let end = readOut.writingEnds else { return nil }
        let left = (Double(end) - pulse.macClock(at: now)) / 1000
        return left > 0 ? left : nil
    }

    /// Since a moment on the Mac's clock, in seconds.
    public func age(of time: Int, at now: Pulse.Moment) -> Double? { pulse.map { max(0, ($0.macClock(at: now) - Double(time)) / 1000) } }

    /// Commands that won't get an answer any more.
    private func settle() {
        for id in askers.keys where desk.command(id) == nil { askers.removeValue(forKey: id)?.resume(returning: .lost) }
    }

    // MARK: What the app does

    /// Also while a question of the system is on the screen.
    public func becameInactive() {
        isActive = false
        letGo()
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
            if returnsWhenActive, let target {
                tries = 0
                go(to: target, stays: true)
            }
        }
    }

    /// The connection is closed in the background and opened again after it (section 9).
    public func wentToBackground() {
        // Writing is open only as long as the app is on the screen (section 7.6).
        hideWriting()
        if let current { target = .mac(current.mac) } else if page != .open, !isReturning { return }
        returnsWhenActive = page == .open
        letGo()
        stopAttempt()
        closeCurrent()
    }

    // MARK: The way to the Mac

    /// Quietly: the failure stays on the screen until it is known that it is over. Stays: so does the open page, with its old values.
    private func go(to target: Target, quietly: Bool = false, stays: Bool = false, again: Bool = false) {
        let resume = resume(for: target)
        stopAttempt()
        closeCurrent()
        self.target = target
        isReturning = stays
        lastTry = moment()
        hasRetried = quietly
        if !stays {
            tries = 0
            desk = Desk()
            settle()
            writing.forget()
            door.forget()
            readOut = ReadOut()
            shown = nil
            liveness = .live
            if !quietly { page = .connecting(target.name) }
        }
        let number = attemptNumber, name = name ?? kind.name(typed: "")
        let step: @Sendable (Handshake.Step) -> Void = { [weak self] step in Task { @MainActor in self?.take(step, number) } }
        attempt = Task { [weak self, opener, kind] in
            let result: Result<OpenMac, ConnectFailure>
            do throws(ConnectFailure) {
                switch target {
                case .mac(let mac): result = .success(try await opener.connect(to: mac, resume: resume, step: step))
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
                if stays {
                    if failure == .unreachable || failure.hasNoScreen { goAgain() } else if page == .open { fail(.connecting(failure)) }
                } else if !again, failure.hasNoScreen { go(to: self.target ?? target, again: true) } else { fail(.connecting(failure)) }
            }
        }
    }

    private func isReturning(to mac: PairedMac) -> Bool {
        if isReturning, case .mac(let one) = target { one.id == mac.id } else { false }
    }

    /// Where the Mac goes on from, if it is still the same run of AV Gen (section 9).
    private func resume(for target: Target) -> Handshake.Resume? {
        guard case .mac(let mac) = target, let origin, origin.mac == mac.id, state.seq > 0 else { return nil }
        return Handshake.Resume(epoch: origin.epoch, seq: state.seq)
    }

    private static let waits = [Duration.milliseconds(500), .seconds(1), .seconds(2), .seconds(4)]

    /// Once more after 0.5, 1, 2, 4 and then every 5 seconds, from one try to the next (section 9).
    private func goAgain() {
        guard let target else { return }
        let wait = tries < Self.waits.count ? Self.waits[tries] : .seconds(5)
        tries += 1
        isReturning = true
        let rest = lastTry.map { max(.zero, wait - (moment() - $0)) } ?? wait
        nextTry = Task { [weak self, sleep] in
            try? await sleep(rest)
            if !Task.isCancelled { self?.go(to: target, stays: true) }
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
        isReturning = false
        origin = (mac.id, open.welcome.epoch)
        if !open.welcome.resumed { state = RemoteState() }
        // What has changed meanwhile comes now. If nothing has, this is all there is.
        hasState = false
        shown = Shown(name: open.welcome.macName, link: open.welcome.link)
        pulse = Pulse(clock: open.welcome.clock, at: moment())
        if open.welcome.link == .bluetooth { desk.movesEvery = .milliseconds(100) }
        // Somebody who looks at the list meanwhile stays there.
        if page != .list { page = .open }
        if wantsMeters { choose(meters: true) }
        for message in desk.again(at: moment()) { open.send(message) }
        settle()
        if open.welcome.resumed, open.welcome.seq == state.seq { complete() }
        // At once as well: the clock of `welcome` has no way to tell how long it was under way.
        sendPing()
        ping = Task { [weak self, sleep] in
            var second = 0
            while !Task.isCancelled {
                do { try await sleep(.seconds(1)) } catch { return }
                guard let self, !Task.isCancelled else { return }
                if pulse?.isLost(at: moment()) == true { return lost(.unreachable) }
                second += 1
                // The Mac lets go of a button after 3 seconds of silence.
                if .seconds(second) >= Pulse.interval || !desk.held.isEmpty {
                    second = 0
                    sendPing()
                }
            }
        }
        session = Task { [weak self] in
            var end = ConnectFailure.unreachable
            reading: for await event in open.events {
                guard case .message(let json) = event else { continue }
                let message = try? MacMessage(json)
                self?.heard(message)
                switch message {
                case .state(let change): self?.join(change)
                case .meters(let new): self?.move(new)
                case .done(let done): self?.done(done)
                case .no(let no): self?.refused(no)
                case .bye(let bye):
                    end = bye.failure
                    break reading
                default: break
                }
            }
            if !Task.isCancelled { self?.lost(end) }
        }
    }

    private func sendPing() {
        guard let message = pulse?.ping(at: moment()) else { return }
        current?.send(message)
    }

    private func heard(_ message: MacMessage?) {
        pulse?.heard(message, at: moment())
        if hasState { liveness = pulse?.isBusy == true ? .busy : .live }
        if !isUsable { desk.dropAll() }
        if case .pong? = message { Task { await door.goOn() } }
    }

    private func done(_ done: MacMessage.Done) {
        switch desk.command(done.id) {
        case .prepareShow: looked(ShowCheck(done.data))
        case .startShow: closeShowStart()
        case .unlockWriting: hidesWriting = false
        default: break
        }
        desk.done(done, joined: state.seq)
        askers.removeValue(forKey: done.id)?.resume(returning: .done(done.data))
    }

    private func refused(_ no: MacMessage.Refusal) {
        // The app's own faults (section 8.1). Nothing of the person's is in them.
        if let reason = no.reason, [.badArguments, .idReused, .wrongKind, .badValue, .tooFast].contains(reason) { Self.log.fault("refused: \(reason.rawValue, privacy: .public)") }
        if no.reason == .unsaved, let cue = desk.command(no.id) { ask(about: cue) }
        let command = desk.command(no.id), sentence = desk.no(no)
        // It waited too long on a dead connection.
        if case .lockWriting = command, no.reason == .expired { return lockHiddenWriting() }
        // Whoever asked says it where it belongs.
        if let asker = askers.removeValue(forKey: no.id) { return asker.resume(returning: .no(no)) }
        switch command {
        case .prepareShow, .startShow:
            // Without the sheet, because the connection was lost in between, it is said on the page.
            if let command, showStart != nil { showRefused(command, no) } else if let sentence { say(sentence) }
        default: if let sentence { say(sentence) }
        }
    }

    private func join(_ change: JSON) {
        // One may have gone while another came: then the count is the same.
        let isAboutMessages = !hasState || change["parts"]?["messages"] != nil
        state.join(change)
        // The first state may come in several messages, and half of one is no state.
        if change["more"]?.bool != true { complete() }
        Task { if isAboutMessages { await door.changed() } else { await door.goOn() } }
    }

    /// The whole state is there.
    private func complete() {
        readOut = ReadOut(state)
        tries = 0
        hasState = true
        liveness = pulse?.isBusy == true ? .busy : .live
        desk.joined(state.seq)
        desk.keepOnly(Set(readOut.controls.filter(\.isFree).map(\.id)))
        if !transportIsUsable { desk.endSong() }
        if let question = unsavedQuestion, question.project != readOut.openEntry || !isUsable { unsavedQuestion = nil }
        if !isUsable { desk.dropAll() }
        if readOut.isShowOn || readOut.can?.contains(.show) != true { closeShowStart() }
        if readOut.conversation == nil, readOut.writingEnds == nil { hidesWriting = false }
        lockHiddenWriting()
    }

    /// Until the Mac has locked it. It stays open there when the connection is lost, and for ten minutes.
    private func lockHiddenWriting() {
        guard hidesWriting, current != nil, readOut.conversation != nil || readOut.writingEnds != nil, !desk.isWaiting(for: .lockWriting) else { return }
        send(.lockWriting)
    }

    private func move(_ new: MacMessage.Meters) {
        guard wantsMeters else { return }
        let now = moment(), time = lastMeters.map { now - $0 } ?? .milliseconds(100)
        lastMeters = now
        if meters.count != new.channels.count { meters = new.channels.map { _ in Meter() } }
        for (index, channel) in new.channels.enumerated() {
            meters[index].level.move(to: channel.level, after: time)
            var peak = Needle()
            peak.move(to: channel.peak, after: .seconds(1))
            meters[index].peak = max(peak.part, meters[index].level.part)
        }
    }

    /// Asks for everything that this version shows, with or without meters (section 6.2).
    private func choose(meters: Bool) {
        current?.send(["t": "sub", "parts": .array(Self.parts.map { .string($0) }), "rate": 10, "meters": meters ? 10 : 0])
    }

    private static let log = Logger(subsystem: "com.avgen.app", category: "commands")
    private static let parts = [
        "app", "access", "project", "show", "projection", "set_list", "transport", "controls", "audio", "midi", "camera", "performance", "devices", "conversation", "messages",
    ]

    /// The open connection is over. The page stays with its old values while the Mac is being reached again.
    private func lost(_ end: ConnectFailure) {
        closeCurrent()
        drop(after: end)
        guard page == .open || page == .list else { return }
        lastTry = moment()
        if end == .unreachable || end.hasNoScreen { goAgain() } else if page == .open { fail(.connecting(end)) }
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
        nextTry?.cancel()
        isReturning = false
        grace?.cancel()
        unasked?.cancel()
        unasked = nil
        isWaiting = false
    }

    private func closeCurrent() {
        session?.cancel()
        ping?.cancel()
        current?.close()
        if current != nil { liveness = .lost }
        nextMove?.cancel()
        nextMove = nil
        said = nil
        unsavedQuestion = nil
        closeShowStart()
        desk.lose()
        current = nil
        settle()
        door.lost()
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

extension MacsModel: MacLine {
    var isLive: Bool { current != nil && liveness == .live }

    func ask(_ command: Command) async -> Answer {
        guard let current else { return .lost }
        let message = desk.request(command, seen: state.seq, at: moment())
        guard let id = message["id"]?.string else { return .lost }
        return await withCheckedContinuation { next in
            askers[id] = next
            current.send(message)
        }
    }

    func hideWriting() {
        hidesWriting = true
        lockHiddenWriting()
    }

    func askForFace(_ bytes: @escaping (ConnectionValues, Data, String) -> Data) async -> FaceAnswer {
        guard let open = current else { return .lost }
        guard let key = open.mac.faceKey else { return .needsPairing }
        switch await ask(.faceChallenge) {
        case .lost: return .lost
        case .no(let no): return no.reason == .noFaceKey ? .needsPairing : .no(no)
        case .done(let data):
            guard let challenge = data?["challenge"]?.string.flatMap(Data.init(base64url:)), challenge.count == 32 else { return .lost }
            do throws(FaceFault) {
                let signature = try await face.sign(bytes(open.values, challenge, open.mac.device), with: key)
                // A signature is good for the connection that it was made for, and no other.
                return current?.values.session == open.values.session ? .signed(signature) : .lost
            } catch {
                switch error {
                case .canceled: return .canceled
                case .isLockedOut: return .lockedOut(face.biometry)
                case .keyIsGone: return .needsPairing
                }
            }
        }
    }
}
