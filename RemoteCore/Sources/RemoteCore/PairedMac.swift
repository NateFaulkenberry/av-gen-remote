import Foundation

/// What is kept of a Mac after pairing, in the Keychain of this device (handoff section 4.2). Never the code's secret.
public struct PairedMac: Codable, Equatable, Identifiable, Sendable {
    /// The Mac's id, as Bonjour announces it.
    public let id: String
    public var name: String
    /// The id that the Mac gave this device.
    public let device: String
    public let fingerprint: Data
    public var hosts: [String], port: UInt16
    public let loginKey: Data, faceKey: Data?
    public var lastUsed: Date?
}
