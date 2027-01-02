import Foundation
import RemoteContract

/// How the device knows its person. Touch ID takes the place of Face ID on a device that has it (kit issue K38).
/// "Face" in the names of the code, as in the kit's protocol, means either.
public enum Biometry: Sendable {
    case faceID, touchID
    public var name: String {
        switch self {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        }
    }

    /// Not in the kit (issue K38).
    var lockedOutWords: String { "\(name) is locked. Lock this device, unlock it with the passcode, and try again." }
}

/// Signs with the Face ID key, which asks for the person's face or finger every time (handoff section 4.2).
public protocol FaceSigner: Sendable {
    var biometry: Biometry { get }
    /// False when the device has neither, or AV Gen may not use it.
    var isAvailable: Bool { get }
    func sign(_ bytes: Data, with stored: Data) async throws(FaceFault) -> Data
}

public enum FaceFault: Error, Sendable {
    /// The person said no, or wasn't recognized. They may try again.
    case canceled
    /// Too many looks went wrong. The system wants the passcode first.
    case isLockedOut
    /// The faces or fingers that the device knows have changed, or there are none. Only pairing again helps.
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
    case signed(Data), canceled, lockedOut(Biometry), needsPairing, lost
    case no(MacMessage.Refusal)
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
