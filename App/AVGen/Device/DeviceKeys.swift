import CryptoKit
import LocalAuthentication
import RemoteCore
import Security

#if targetEnvironment(simulator)
    /// The simulator has no Secure Enclave. This is never compiled for a device.
    nonisolated struct DeviceKeys: KeyMaker {
        private struct Key: DeviceKey {
            let signer: P256.Signing.PrivateKey
            var publicKey: Data { signer.publicKey.x963Representation }
            var stored: Data { signer.rawRepresentation }
            func sign(_ bytes: Data) throws -> Data { try signer.signature(for: bytes).derRepresentation }
        }

        func loginKey() throws -> any DeviceKey { Key(signer: .init()) }
        func faceKey() throws -> (any DeviceKey)? { Key(signer: .init()) }
        func loginKey(from stored: Data) throws -> any DeviceKey { Key(signer: try .init(rawRepresentation: stored)) }
    }
#else
    /// Keys in the Secure Enclave (handoff section 4.2). `stored` is good for nothing on another device.
    nonisolated struct DeviceKeys: KeyMaker {
        private struct Key: DeviceKey {
            let signer: SecureEnclave.P256.Signing.PrivateKey
            var publicKey: Data { signer.publicKey.x963Representation }
            var stored: Data { signer.dataRepresentation }
            func sign(_ bytes: Data) throws -> Data { try signer.signature(for: bytes).derRepresentation }
        }

        /// Usable while the device is unlocked. Nobody is asked.
        func loginKey() throws -> any DeviceKey { try make(kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .privateKeyUsage) }

        /// Every signature asks for Face ID. It stops working when the faces on the device change.
        func faceKey() throws -> (any DeviceKey)? {
            let context = LAContext()
            guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil), context.biometryType == .faceID else { return nil }
            return try make(kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet])
        }

        func loginKey(from stored: Data) throws -> any DeviceKey { Key(signer: try .init(dataRepresentation: stored)) }

        private func make(_ when: CFString, _ flags: SecAccessControlCreateFlags) throws -> Key {
            var error: Unmanaged<CFError>?
            guard let access = SecAccessControlCreateWithFlags(nil, when, flags, &error) else { throw error?.takeRetainedValue() ?? CryptoKitError.invalidParameter as any Error }
            return Key(signer: try .init(accessControl: access))
        }
    }
#endif
