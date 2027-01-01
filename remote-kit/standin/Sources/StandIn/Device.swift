import Foundation
import RemoteContract

final class Device {
    let id: String, name: String, kind: String, key: Data, faceKey: Data?
    var can: [String] = ["watch", "control"]
    var promptEnds: Double?          // seconds since 1970: when the switch turns itself off
    var openUntil = -1.0             // writing is open until then (the Mac's clock, seconds)
    var permissionSeq = 0            // a change of permissions makes the next resume a full state
    var answers: [String: (what: String, answer: JSON?, time: Double)] = [:]
    var tokens = 200.0, tokensAt = 0.0
    var lastPrompt = -1e9, promptsToday = 0
    var read: Set<String> = []
    init(id: String = "d_" + Data.random(16).base64url, name: String, kind: String, key: Data, faceKey: Data?) { self.id = id; self.name = name; self.kind = kind; self.key = key; self.faceKey = faceKey }
}
