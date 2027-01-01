import Foundation
import RemoteContract
import Testing

/// The kit's own files, read where they are.
enum Kit {
    static let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../remote-kit").standardized

    struct Case: CustomTestStringConvertible, Sendable {
        let name: String, value: JSON
        var ok: Bool { value["ok"]?.bool ?? true }
        var testDescription: String { name }
        func text(_ key: String) -> String { value[key]?.string ?? "" }
        func data(_ key: String) -> Data { Data(base64url: text(key)) ?? Data() }
        var values: ConnectionValues { .init(fingerprint: data("fingerprint"), session: data("session")) }
    }

    static func json(_ path: String) throws -> JSON {
        guard let json = JSON(data: try Data(contentsOf: folder.appending(path: path))) else { throw CocoaError(.fileReadCorruptFile) }
        return json
    }

    static func cases(_ file: String) throws -> [Case] {
        try (json("vectors/\(file).json")["cases"]?.array ?? []).map { Case(name: $0["name"]?.string ?? "?", value: $0) }
    }
}
