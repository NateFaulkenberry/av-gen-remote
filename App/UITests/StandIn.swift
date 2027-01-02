import XCTest

/// A stand-in on the Mac, started by `scripts/standin-helper.py`.
struct StandIn {
    private struct Started: Decodable { let id: Int, code: String }
    struct Failure: Error { let what: String }

    let id: Int, code: String

    init(_ arguments: String...) async throws { try await self.init(arguments) }

    init(_ arguments: [String]) async throws {
        let started = try JSONDecoder().decode(Started.self, from: try await Self.ask("start", ["args": arguments]))
        (id, code) = (started.id, started.code)
    }

    func type(_ text: String) async throws { _ = try await Self.ask("type", ["id": id, "text": text]) }
    func wait(_ start: String) async throws { _ = try await Self.ask("wait", ["id": id, "start": start]) }
    func stop() async throws { _ = try await Self.ask("stop", ["id": id]) }

    /// What it is doing, for when it doesn't answer.
    func look() async throws -> String {
        struct Seen: Decodable { let text: String }
        return try await JSONDecoder().decode(Seen.self, from: Self.ask("look", ["id": id])).text
    }

    private static func ask(_ what: String, _ body: [String: Any]) async throws -> Data {
        guard let port = ProcessInfo.processInfo.environment["STANDIN_PORT"], let url = URL(string: "http://127.0.0.1:\(port)/\(what)") else {
            throw Failure(what: "Run the tests with scripts/test-app.sh, which starts the helper for the stand-in.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // To look takes the helper up to 80 seconds on a busy machine.
        request.timeoutInterval = what == "look" ? 100 : 60
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure(what: "\(what) \(body)") }
        return data
    }
}
