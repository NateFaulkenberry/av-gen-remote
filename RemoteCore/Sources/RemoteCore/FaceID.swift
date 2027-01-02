import Foundation
import RemoteContract

/// Signs with the Face ID key, which asks for the person's face every time (handoff section 4.2).
public protocol FaceSigner: Sendable {
    /// False when the device has no Face ID, or AV Gen may not use it.
    var isAvailable: Bool { get }
    func sign(_ bytes: Data, with stored: Data) async throws(FaceFault) -> Data
}

public enum FaceFault: Error, Sendable {
    /// The person said no, or wasn't recognized. They may try again.
    case canceled
    /// Too many looks went wrong. The system wants the passcode first.
    case isLockedOut
    /// The faces on the device have changed, or Face ID is off. Only pairing again helps.
    case keyIsGone
}

/// What came of one command that somebody waits for.
enum Answer: Sendable {
    case done(JSON?), no(MacMessage.Refusal)
    /// The connection is over, and the command isn't sent again.
    case lost
}

/// What came of a fresh challenge and a look at the person's face.
enum FaceAnswer: Sendable {
    case signed(Data), canceled, lockedOut, needsPairing, lost
    case no(MacMessage.Refusal)

    /// Not in the kit (issue K38).
    static let lockedOutWords = "Face ID is locked. Lock this device, unlock it with the passcode, and try again."
}

/// What the pages for writing and approving need of the connection.
@MainActor protocol MacLine: AnyObject {
    /// There is a connection, and it is alive.
    var isLive: Bool { get }
    func ask(_ command: Command) async -> Answer
    /// Nothing that was written is shown from now on, and the Mac locks it as soon as it can be told.
    func hideWriting()
    /// `bytes`: what is signed, from the connection, the challenge and this device's id.
    func askForFace(_ bytes: @escaping (ConnectionValues, Data, String) -> Data) async -> FaceAnswer
}
