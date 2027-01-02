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

    /// Signs without asking. For UI tests `AVGEN_FACE` says what came of the look: "no", "changed", "locked" or "none". `AVGEN_TOUCH`: a device with Touch ID.
    nonisolated struct DeviceFace: FaceSigner {
        private let mood = ProcessInfo.processInfo.environment["AVGEN_FACE"]
        var biometry: Biometry { ProcessInfo.processInfo.environment["AVGEN_TOUCH"] == nil ? .faceID : .touchID }
        var isAvailable: Bool { mood != "none" }
        func sign(_ bytes: Data, with stored: Data) async throws(FaceFault) -> Data {
            switch mood {
            case "no": throw .canceled
            case "changed": throw .keyIsGone
            case "locked": throw .isLockedOut
            default: do { return try DeviceKeys().loginKey(from: stored).sign(bytes) } catch { throw .keyIsGone }
            }
        }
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

        /// Every signature asks for Face ID or Touch ID. It stops working when the faces or fingers that the device knows change.
        func faceKey() throws -> (any DeviceKey)? {
            guard DeviceFace().isAvailable else { return nil }
            return try make(kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet])
        }

        func loginKey(from stored: Data) throws -> any DeviceKey { Key(signer: try .init(dataRepresentation: stored)) }

        private func make(_ when: CFString, _ flags: SecAccessControlCreateFlags) throws -> Key {
            var error: Unmanaged<CFError>?
            guard let access = SecAccessControlCreateWithFlags(nil, when, flags, &error) else { throw error?.takeRetainedValue() ?? CryptoKitError.invalidParameter as any Error }
            return Key(signer: try .init(accessControl: access))
        }
    }

    /// Asks for the person's face or finger anew for every signature.
    nonisolated struct DeviceFace: FaceSigner {
        /// Known only after the question whether it can be used.
        var biometry: Biometry {
            let context = LAContext()
            _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
            return context.biometryType == .touchID ? .touchID : .faceID
        }

        var isAvailable: Bool {
            let context = LAContext()
            var error: NSError?
            let can = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            // Locked after too many tries, it is there all the same.
            return [.faceID, .touchID].contains(context.biometryType) && (can || error?.code == LAError.biometryLockout.rawValue)
        }

        /// Not on the main actor: the Secure Enclave takes its time.
        @concurrent func sign(_ bytes: Data, with stored: Data) async throws(FaceFault) -> Data {
            let context = LAContext()
            // The passcode is no substitute, so there is no button for it.
            context.localizedFallbackTitle = ""
            defer { context.invalidate() }
            do {
                // First the look, so that what went wrong with it and what is wrong with the key are told apart.
                guard try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "AV Gen checks that it's you.") else { throw FaceFault.canceled }
            } catch let error as LAError {
                switch error.code {
                case .biometryLockout: throw .isLockedOut
                case .biometryNotAvailable, .biometryNotEnrolled, .passcodeNotSet: throw .keyIsGone
                default: throw .canceled
                }
            } catch { throw .canceled }
            do {
                return try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: stored, authenticationContext: context).signature(for: bytes).derRepresentation
            } catch { throw .keyIsGone }
        }
    }
#endif
