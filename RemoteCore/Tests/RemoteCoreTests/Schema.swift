import Foundation
import RemoteContract

/// Checks a message against the kit's schema. It knows the keywords that the schema uses and fails on any other,
/// so a new edition can't be half checked without notice.
struct Schema {
    struct UnknownKeyword: Error { let name: String }
    let root: JSON
    private static let ignored: Set = ["$schema", "$id", "title", "description", "$defs", "x-permission", "x-status"]

    init() throws { root = try Kit.json("schema/remote-v1.schema.json") }

    func accepts(_ message: JSON, as definition: String? = nil) throws -> Bool {
        guard let definition else { return try fits(message, root) }
        guard let schema = root["$defs"]?[definition] else { throw UnknownKeyword(name: definition) }
        return try fits(message, schema)
    }

    private func fits(_ value: JSON, _ schema: JSON) throws -> Bool {
        if let allowed = schema.bool { return allowed }
        for (keyword, rule) in schema.object ?? [:] where !Self.ignored.contains(keyword) {
            guard try fits(value, keyword, rule, schema) else { return false }
        }
        return true
    }

    private func fits(_ value: JSON, _ keyword: String, _ rule: JSON, _ schema: JSON) throws -> Bool {
        switch keyword {
        case "$ref":
            guard let name = rule.string?.split(separator: "/").last, let target = root["$defs"]?[String(name)] else { throw UnknownKeyword(name: "\(rule)") }
            return try fits(value, target)
        case "oneOf": return try (rule.array ?? []).filter { try fits(value, $0) }.count == 1
        case "const": return value == rule
        case "enum": return rule.array?.contains(value) ?? false
        case "type": return try (rule.array ?? [rule]).contains { try isOf(value, type: $0) }
        case "minimum": return value.number.map { $0 >= rule.number ?? 0 } ?? true
        case "maximum": return value.number.map { $0 <= rule.number ?? 0 } ?? true
        case "minLength": return value.string.map { $0.unicodeScalars.count >= rule.int ?? 0 } ?? true
        case "maxLength": return value.string.map { $0.unicodeScalars.count <= rule.int ?? 0 } ?? true
        case "pattern": return try value.string.map { try $0.contains(Regex(rule.string ?? "")) } ?? true
        case "minItems": return value.array.map { $0.count >= rule.int ?? 0 } ?? true
        case "maxItems": return value.array.map { $0.count <= rule.int ?? 0 } ?? true
        case "items": return try value.array?.allSatisfy { try fits($0, rule) } ?? true
        case "required": return value.object.map { o in (rule.array ?? []).allSatisfy { $0.string.map { o[$0] != nil } ?? false } } ?? true
        case "properties":
            return try value.object?.allSatisfy { key, v in try rule[key].map { try fits(v, $0) } ?? true } ?? true
        case "additionalProperties":
            let named = schema["properties"]?.object ?? [:]
            return try value.object?.allSatisfy { key, v in try named[key] != nil || fits(v, rule) } ?? true
        default: throw UnknownKeyword(name: keyword)
        }
    }

    private func isOf(_ value: JSON, type: JSON) throws -> Bool {
        switch type.string {
        case "object": value.object != nil
        case "array": value.array != nil
        case "string": value.string != nil
        case "number": value.number != nil
        case "integer": value.int != nil
        case "boolean": value.bool != nil
        case "null": value == .null
        default: throw UnknownKeyword(name: "type \(type)")
        }
    }
}
