// Characters a person can't see, or that change how the text around them looks. The app draws each one as a marked box.
import Foundation

public struct HiddenCharacter: Equatable, Sendable {
    public var at: Int      // counted in Unicode scalars from the start of the text
    public var name: String // "zero width space"
    public var code: String // "U+200B"
}
private let plainNames: [UInt32: String] = [
    0x200B: "zero width space", 0x200C: "zero width non-joiner", 0x200D: "zero width joiner", 0x2060: "word joiner", 0xFEFF: "byte order mark",
    0x200E: "left to right mark", 0x200F: "right to left mark", 0x202A: "left to right embedding", 0x202B: "right to left embedding",
    0x202C: "end of direction", 0x202D: "left to right", 0x202E: "right to left", 0x2066: "left to right isolate", 0x2067: "right to left isolate",
    0x2068: "first strong isolate", 0x2069: "end of isolate", 0x00AD: "soft hyphen", 0x00A0: "no-break space", 0x3164: "hangul filler",
    0x2028: "line separator", 0x2029: "paragraph separator", 0x0000: "null", 0x001B: "escape", 0x000D: "carriage return",
]
public func hiddenCharacters(in text: String) -> [HiddenCharacter] {
    var out: [HiddenCharacter] = []
    for (i, u) in text.unicodeScalars.enumerated() {
        if u.value == 0x20 || u.value == 0x0A || u.value == 0x09 { continue }
        let p = u.properties
        let hidden: Bool
        switch p.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator, .spaceSeparator, .privateUse, .unassigned, .surrogate: hidden = true
        default: hidden = p.isDefaultIgnorableCodePoint
        }
        if hidden { out.append(HiddenCharacter(at: i, name: plainNames[u.value] ?? p.name?.lowercased() ?? "hidden character", code: String(format: "U+%04X", u.value))) }
    }
    return out
}
