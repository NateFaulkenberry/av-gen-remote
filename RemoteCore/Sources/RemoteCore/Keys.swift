import Foundation

/// A P-256 key that signs for this device. The real ones never leave the Secure Enclave.
public protocol DeviceKey: Sendable {
    /// X9.63, 65 bytes.
    var publicKey: Data { get }
    /// What the Keychain keeps, and `KeyMaker` makes the key from again.
    var stored: Data { get }
    /// The signature in DER.
    func sign(_ bytes: Data) throws -> Data
}

/// Makes the two keys of handoff section 4.2, new ones for every pairing.
public protocol KeyMaker: Sendable {
    func loginKey() throws -> any DeviceKey
    /// Nil on a device without Face ID and Touch ID.
    func faceKey() throws -> (any DeviceKey)?
    func loginKey(from stored: Data) throws -> any DeviceKey
}
