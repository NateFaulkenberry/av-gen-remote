// Makes the app's icon from the layers of the Mac app's icon: AV, with the colored bars under it.
// Run in the repository's folder: swift App/IconSource/make-icon.swift
import AppKit

let kit = "remote-kit/brand", out = "App/AVGen/Assets.xcassets/AppIcon.appiconset"

/// What stands between <svg …> and </svg>.
func inside(_ path: String) throws -> String {
    let text = try String(contentsOfFile: path, encoding: .utf8)
    guard let start = text.range(of: ">"), let end = text.range(of: "</svg>") else { fatalError("\(path) is no SVG") }
    return String(text[start.upperBound ..< end.lowerBound])
}

/// The layers all name their gradients g and h, so each gets names of its own. Tinted: white, as iOS colors it.
func layer(_ name: String, tinted: Bool) throws -> String {
    var text = try inside("\(kit)/app-icon-mac/AVGen.icon/Assets/layer-\(name).svg")
    for id in ["g", "h"] {
        text = text.replacingOccurrences(of: "id=\"\(id)\"", with: "id=\"\(name)-\(id)\"")
            .replacingOccurrences(of: "url(#\(id))", with: tinted ? "#fff" : "url(#\(name)-\(id))")
    }
    return text
}

for look in ["light", "dark", "tinted"] {
    // The background is that of the kit's phone icon.
    let old = try inside("\(kit)/ios-icon/\(look).svg")
    guard let start = old.range(of: "<linearGradient id=\"bg\""), let end = old.range(of: "</linearGradient>", range: start.lowerBound ..< old.endIndex) else { fatalError("no background") }
    let ground = "<defs>\(old[start.lowerBound ..< end.upperBound])</defs><rect width=\"1024\" height=\"1024\" fill=\"url(#bg)\"/>"
    let art = try ["lines", "letters", "bars"].map { try layer($0, tinted: look == "tinted") }.joined()
    let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"1024\" height=\"1024\" viewBox=\"0 0 1024 1024\">\(ground)\(art)</svg>"
    // No transparency: the App Store refuses an icon that has it.
    guard let image = NSImage(data: Data(svg.utf8)), let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { fatalError("can't draw") }
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    image.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024))
    guard let picture = context.makeImage(), let png = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:]) else { fatalError("can't save") }
    try png.write(to: URL(fileURLWithPath: "\(out)/\(look).png"))
}
