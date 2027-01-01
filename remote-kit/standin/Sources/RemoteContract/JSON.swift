// A JSON value, strict about what is a number and what is true or false, and how changes are joined into the state.
import Foundation

public enum JSON: Codable, Equatable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSON]), object([String: JSON])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSON].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let n): if n == n.rounded(), abs(n) < 9e15 { try c.encode(Int64(n)) } else { try c.encode(n) }
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }
    public init?(data: Data) { guard let v = try? JSONDecoder().decode(JSON.self, from: data) else { return nil }; self = v }
    public var data: Data { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return try! e.encode(self) }
    public var text: String { String(decoding: data, as: UTF8.self) }

    public subscript(_ k: String) -> JSON? { if case .object(let o) = self { return o[k] }; return nil }
    public var string: String? { if case .string(let s) = self { return s }; return nil }
    public var number: Double? { if case .number(let n) = self { return n }; return nil }
    public var int: Int? { number.flatMap { $0 == $0.rounded() && abs($0) < 9e15 ? Int($0) : nil } }
    public var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    public var array: [JSON]? { if case .array(let a) = self { return a }; return nil }
    public var object: [String: JSON]? { if case .object(let o) = self { return o }; return nil }
}
extension JSON: ExpressibleByStringLiteral, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral, ExpressibleByBooleanLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {
    public init(stringLiteral v: String) { self = .string(v) }
    public init(floatLiteral v: Double) { self = .number(v) }
    public init(integerLiteral v: Int) { self = .number(Double(v)) }
    public init(booleanLiteral v: Bool) { self = .bool(v) }
    public init(arrayLiteral v: JSON...) { self = .array(v) }
    public init(dictionaryLiteral v: (String, JSON)...) { self = .object(Dictionary(v, uniquingKeysWith: { $1 })) }
}

/// Joins a change into a value (JSON Merge Patch, RFC 7396): objects are joined, null takes a field away, anything else replaces.
public func joining(_ change: JSON, into old: JSON?) -> JSON {
    guard case .object(let c) = change else { return change }
    var o = old?.object ?? [:]
    for (k, v) in c { if v == .null { o[k] = nil } else { o[k] = joining(v, into: o[k]) } }
    return .object(o)
}
/// The change that turns `old` into `new`; nil when they are equal.
public func change(from old: JSON?, to new: JSON) -> JSON? {
    if old == new { return nil }
    guard let a = old?.object, let b = new.object else { return new }
    var out: [String: JSON] = [:]
    for k in a.keys where b[k] == nil { out[k] = .null }
    for (k, v) in b { if let c = change(from: a[k], to: v) { out[k] = c } }
    return .object(out)
}

/// The app's copy of the Mac's state. Give it every `state` message in order.
public struct RemoteState: Equatable, Sendable {
    public var parts: [String: JSON] = [:]
    /// The number to send as `resume.seq`. It moves only when a message without `more` was joined.
    public var seq = 0
    public init() {}
    public mutating func join(_ m: JSON) {
        if m["full"]?.bool == true { parts = [:]; seq = 0 } // until the last piece is in, a resume must ask for everything
        for w in m["whole"]?.array ?? [] { if let n = w.string { parts[n] = nil } }
        for (n, v) in m["parts"]?.object ?? [:] { if v == .null { parts[n] = nil } else { parts[n] = joining(v, into: parts[n]) } }
        if m["more"]?.bool != true, let s = m["seq"]?.int { seq = s }
    }
}
