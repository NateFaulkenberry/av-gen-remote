import Foundation

public enum DeviceKind: String, Codable, Sendable {
    case iphone, ipad

    /// The name that is sent to the Mac, from what the person typed (handoff section 2.2): 1 to 64 Unicode scalars.
    /// It is cut between characters, so that no half emoji is left.
    public func name(typed: String) -> String {
        var clean = String.UnicodeScalarView()
        clean.append(contentsOf: typed.unicodeScalars.filter { ![.control, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) })
        var name = "", length = 0
        for character in String(clean).trimmingCharacters(in: .whitespacesAndNewlines) {
            length += character.unicodeScalars.count
            if length > 64 { break }
            name.append(character)
        }
        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? (self == .ipad ? "iPad" : "iPhone") : name
    }
}
