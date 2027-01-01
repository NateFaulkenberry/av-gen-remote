/// What can go wrong on the way to a Mac, and on the connection.
public enum Problem: Equatable, Sendable {
    case connecting(ConnectFailure)
    case cameraRefused
    /// Scanned or pasted, but not a pairing code of AV Gen.
    case notOurCode
    /// The clipboard gave no text: the person didn't allow it, or there is none.
    case pasteRefused
    case codeOfAnotherVersion
}

/// A failure screen: one mark, one sentence, one button (handoff section 2.3). The table is here and nowhere else.
public struct Failure: Equatable, Sendable {
    public enum Mark: Sendable { case clock, warning, bad, notAllowed, unplugged }
    public enum Button: Equatable, Sendable { case scanNew, scanAgain, tryAgain, connect, openSettings }
    public enum Extra: Equatable, Sendable { case otherMacs, pasteCode }

    public let problem: Problem
    public let mark: Mark
    public let button: Button
    public private(set) var detail: String?
    public private(set) var extra: Extra?
    /// The button can't be used before this is over.
    public private(set) var wait: Duration?
    private let words: String

    /// The sentence. `secondsLeft` is for the one that counts down.
    public func sentence(secondsLeft: Int = 0) -> String {
        guard wait != nil, secondsLeft > 0 else { return words }
        return "\(words), so wait \(secondsLeft) \(secondsLeft == 1 ? "second" : "seconds")"
    }

    /// `mac`: its name, empty if it gave none. `isPaired`: this device knows the Mac already, so there is a list to go to (K26).
    public init(_ problem: Problem, mac name: String, kind: DeviceKind, isPaired: Bool = false) {
        let this = kind == .ipad ? "this iPad" : "this iPhone", mac = name.isEmpty ? "the Mac" : name
        self.problem = problem
        let row = Self.row(problem, mac, this)
        mark = row.mark
        button = row.button
        words = row.words.prefix(1).uppercased() + row.words.dropFirst()
        switch problem {
        case .connecting(.notTheMac): detail = "Nothing was sent to it."
        case .connecting(.goodbye(.removed, _)), .connecting(.goodbye(.unknownDevice, _)), .connecting(.goodbye(.closing, _)): extra = .otherMacs
        case .connecting(.goodbye(.tooManyTries, let wait)): self.wait = wait
        case .cameraRefused: extra = .pasteCode
        default: break
        }
        if isPaired, case .connecting = problem { extra = .otherMacs }
    }

    private typealias Row = (mark: Mark, words: String, button: Button)

    private static func row(_ problem: Problem, _ mac: String, _ this: String) -> Row {
        switch problem {
        case .cameraRefused: (.notAllowed, "AV Gen may not use the camera", .openSettings)
        case .notOurCode: (.warning, "This is not a code from AV Gen", .scanAgain)
        case .pasteRefused: (.warning, "AV Gen couldn't read the code", .scanAgain)
        // "Open App Store" takes the place of this button and of the one for `appTooOld` when the app is in the App Store.
        case .codeOfAnotherVersion: (.warning, "Update AV Gen on \(this)", .scanAgain)
        case .connecting(let failure): row(failure, mac, this)
        }
    }

    private static func row(_ failure: ConnectFailure, _ mac: String, _ this: String) -> Row {
        switch failure {
        case .notTheMac: (.warning, "This is not the Mac from the code", .scanAgain)
        case .localNetworkDenied: (.notAllowed, "AV Gen may not use the local network", .openSettings)
        case .unreachable, .canceled: (.warning, "\(mac) doesn't answer", .tryAgain)
        case .appTooOld: (.warning, "Update AV Gen on \(this)", .tryAgain)
        case .macTooOld: (.warning, "Update AV Gen on \(mac)", .tryAgain)
        case .unknownGoodbye(let say): (.warning, say, .tryAgain)
        case .fault: (.warning, "Something went wrong in AV Gen on \(this)", .tryAgain)
        case .goodbye(let reason, _): row(reason, mac, this)
        }
    }

    private static func row(_ reason: GoodbyeReason, _ mac: String, _ this: String) -> Row {
        switch reason {
        case .codeOver, .badProof: (.clock, "This code has expired", .scanNew)
        case .notAllowed: (.bad, "\(mac) didn't allow \(this)", .scanAgain)
        case .removed, .unknownDevice: (.notAllowed, "\(this) was removed at the Mac", .scanNew)
        case .closing: (.unplugged, "AV Gen was closed on the Mac", .connect)
        case .noAnswer: (.clock, "Nobody chose Allow on \(mac)", .scanNew)
        case .devicesFull: (.warning, "\(mac) has 8 devices already, so one must be removed there first", .scanNew)
        case .tooManyConnected: (.warning, "Four devices are connected to \(mac) already", .tryAgain)
        case .tooManyTries: (.clock, "Too many tries", .tryAgain)
        case .off: (.unplugged, "Remote access was turned off on \(mac)", .connect)
        case .badSignature: (.bad, "\(mac) didn't accept \(this)", .scanNew)
        case .version, .badMessage, .tooBig: (.warning, "Something went wrong in AV Gen on \(this)", .tryAgain)
        // These have no screen of their own: the app connects again. This is for when that didn't help.
        case .tooSlow, .linkSlow, .quiet, .replaced: (.warning, "\(mac) doesn't answer", .tryAgain)
        }
    }
}
