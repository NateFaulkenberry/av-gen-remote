import RemoteContract

/// One of the project's own controls (handoff section 6.3).
public struct Control: Identifiable, Equatable, Sendable {
    public struct Choice: Hashable, Sendable { public let name: String, value: Double }
    public enum Kind: Equatable, Sendable {
        case slider(min: Double, max: Double, digits: Int)
        case toggle, button
        case choices([Choice])
    }

    public enum Holder: Equatable, Sendable { case mac, you, other(String?) }

    public let id: String, label: String, kind: Kind, value: Double, holder: Holder?

    /// Nobody else is moving it.
    public var isFree: Bool { holder == nil || holder == .you }

    public init(id: String, label: String, kind: Kind, value: Double, holder: Holder?) {
        self.id = id
        self.label = label
        self.kind = kind
        self.value = value
        self.holder = holder
    }

    /// Nil for what can't be drawn: a kind that isn't known, or a slider without a range.
    init?(id: String, _ part: JSON) {
        guard let label = part["label"]?.string, let value = part["value"]?.number, value.isFinite else { return nil }
        var shown = value
        let kind: Kind
        switch part["kind"]?.string {
        case "slider":
            guard let min = part["min"]?.number, let max = part["max"]?.number, min < max, (max - min).isFinite else { return nil }
            kind = .slider(min: min, max: max, digits: Swift.min(Swift.max(part["digits"]?.int ?? 2, 0), 6))
            shown = Swift.min(Swift.max(value, min), max)
        case "switch": kind = .toggle
        case "button": kind = .button
        case "choices":
            kind = .choices((part["choices"]?.array ?? []).compactMap { one in
                one["name"]?.string.flatMap { name in one["value"]?.number.map { Choice(name: name, value: $0) } }
            })
        default: return nil
        }
        let holder: Holder? = switch part["held"]?["who"]?.string {
        case "mac": .mac
        case "you": .you
        case "other": .other(part["held"]?["name"]?.string)
        default: nil
        }
        self.init(id: id, label: label, kind: kind, value: shown, holder: holder)
    }

    /// In the order of the Mac.
    static func all(_ part: JSON?) -> [Control] {
        (part?.object ?? [:])
            .sorted { ($0.value["pos"]?.int ?? .max, $0.key) < ($1.value["pos"]?.int ?? .max, $1.key) }
            .compactMap { Control(id: $0.key, $0.value) }
    }
}
