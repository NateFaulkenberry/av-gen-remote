#if os(macOS)
    import CryptoKit
    import Foundation
    import RemoteContract
    import RemoteCore
    import Synchronization

    /// A stand-in of the test's own, on a free port. `scripts/check-kit.sh` builds it.
    final class StandIn: Sendable {
        struct Failure: Error, CustomStringConvertible { let description: String }
        private let process = Process(), input = Pipe()
        private let lines: AsyncStream<String>

        init(_ arguments: String...) throws {
            let program = Kit.folder.appending(path: "../build/standin/debug/standin").standardized
            guard FileManager.default.isExecutableFile(atPath: program.path) else { throw Failure(description: "No stand-in. Run scripts/check-kit.sh first.") }
            let output = Pipe(), (printed, feed) = AsyncStream.makeStream(of: String.self)
            lines = printed
            let rest = Mutex("")
            output.fileHandleForReading.readabilityHandler = { handle in
                let text = String(decoding: handle.availableData, as: UTF8.self)
                if text.isEmpty { handle.readabilityHandler = nil; feed.finish(); return }
                rest.withLock { rest in
                    rest += text
                    while let end = rest.firstIndex(of: "\n") { feed.yield(String(rest[..<end])); rest = String(rest[rest.index(after: end)...]) }
                }
            }
            process.executableURL = program
            process.arguments = arguments
            process.standardInput = input
            process.standardOutput = output
            try process.run()
        }

        deinit { process.terminate() }

        /// The next line that starts like this; earlier ones are dropped. Ends with an error when the stand-in ends.
        func line(_ start: String) async throws -> String {
            for await line in lines where line.hasPrefix(start) { return line }
            throw Failure(description: "The stand-in ended before \(start)")
        }

        func type(_ command: String) async throws {
            try input.fileHandleForWriting.write(contentsOf: Data("\(command)\n".utf8))
        }

        func code() async throws -> PairingCode { try PairingCode(text: String(try await line("CODE ").dropFirst(5))) }
    }

    struct SoftwareKey: DeviceKey {
        let signer: P256.Signing.PrivateKey
        var publicKey: Data { signer.publicKey.x963Representation }
        var stored: Data { signer.rawRepresentation }
        func sign(_ bytes: Data) throws -> Data { try signer.signature(for: bytes).derRepresentation }
    }

    struct SoftwareKeys: KeyMaker {
        func loginKey() throws -> any DeviceKey { SoftwareKey(signer: .init()) }
        func faceKey() throws -> (any DeviceKey)? { SoftwareKey(signer: .init()) }
        func loginKey(from stored: Data) throws -> any DeviceKey { SoftwareKey(signer: try .init(rawRepresentation: stored)) }
    }

    /// A face that says yes, unless a test wants something else.
    final class SoftwareFace: FaceSigner {
        enum Mood: Sendable { case yes, no, changed, wrongKey }
        let mood = Mutex(Mood.yes)
        var biometry: Biometry { .faceID }
        var isAvailable: Bool { true }
        func sign(_ bytes: Data, with stored: Data) async throws(FaceFault) -> Data {
            switch mood.withLock({ $0 }) {
            case .no: throw .canceled
            case .changed: throw .keyIsGone
            case .wrongKey: return (try? P256.Signing.PrivateKey().signature(for: bytes).derRepresentation) ?? Data()
            case .yes:
                guard let key = try? P256.Signing.PrivateKey(rawRepresentation: stored), let signature = try? key.signature(for: bytes) else { throw .keyIsGone }
                return signature.derRepresentation
            }
        }
    }
#endif
