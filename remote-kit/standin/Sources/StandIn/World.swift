// A small made-up AV Gen: five projects, controls that move, a song that plays, a conversation, messages that wait.
import Foundation
import RemoteContract

typealias Obj = [String: JSON]

struct Mover: Equatable { var device: String?; var name: String } // device nil: the Mac

struct Control {
    var label: String, kind: String, value = 0.0, min = 0.0, max = 1.0, digits = 2
    var choices: [(String, Double)] = []
    var heldAtMac = false
    var mover: Mover?, movedAt = -1e9, pressed = false
    func holder(_ now: Double) -> Mover? {
        if heldAtMac { return Mover(device: nil, name: "") }
        if let m = mover, m.device != nil, pressed || now - movedAt < 1 { return m }
        return nil
    }
}
struct Project { var id: String, name: String, controls: [(String, Control)], states: [String], presets: [String], scene: String, missing = false, song = true }
struct Waiting { var id: String, name: String, signer: String?, text: String, state = "waiting", received: Int }

final class World {
    let epoch = "e_" + Data.random(8).base64url
    let born = Date()
    var now: Double { Date().timeIntervalSince(born) }
    var clock: Int { Int(now * 1000) }

    // Numbered state: one number for the whole, and for each part the number of its last change.
    private(set) var seq = 1
    private(set) var changed: [String: Int] = [:]
    private var byWhom: [String: [(seq: Int, device: String?)]] = [:] // changes made by somebody, for `seen`
    func touch(_ parts: String..., by device: String?? = nil) {
        seq += 1
        for p in parts { changed[p] = seq; if let device { byWhom[p, default: []].append((seq, device)); if byWhom[p]!.count > 50 { byWhom[p]!.removeFirst() } } }
    }
    func changedByAnother(_ part: String, since: Int, than device: String) -> Bool { (byWhom[part] ?? []).contains { $0.seq > since && $0.device != device } }

    var projects: [Project]
    var current = 0, controls: [String: Control] = [:], order: [String] = []
    var unsaved = false, neverSaved = false, saveFails = false, viewFails = false, saveSeconds = 0.0, scene = "Harbor", tempo = 118.0
    var loading: (index: Int, ends: Double)?, loadSeconds = 2.0, loadError: (String, String)?
    var playing = "stopped", at = 0.0, atClock = 0.0, length = 252.0
    var window = "open", agentWorking = false, takePlaying = false
    var showSince: Int?, macAsks: String?, movedInShow = false
    var projecting = false, display = "Studio Display", displayFound = true
    var inputOpen = false, soundIsInput = false
    var busyUntil = -1e9, busySince = -1e9
    var ticket: (id: String, ends: Double, facts: String, blocked: Bool, input: Bool)?
    var entries: [(id: String, who: String, name: String?, text: String, time: Int)] = []
    var question: Obj?, orchestratorWorking = false, later: [(Double, () -> Void)] = []
    var waiting: [Waiting] = [], blocked: Set<String> = []

    init() {
        func s(_ l: String, _ v: Double, max: Double = 1) -> Control { Control(label: l, kind: "slider", value: v, max: max) }
        projects = [
            Project(id: "prj_1", name: "Night Harbor", controls: [("ctl_1", s("Glow", 0.62)), ("ctl_2", s("Fog", 0.3)), ("ctl_3", s("Camera speed", 1, max: 2)),
                ("ctl_4", Control(label: "Look", kind: "choices", value: 0.5, choices: [("Dusk", 0), ("Harbor", 0.5), ("Neon", 1)])), ("ctl_5", Control(label: "Rain", kind: "switch", value: 1)),
                ("ctl_6", Control(label: "Flash", kind: "button")), ("ctl_7", Control(label: "Next look", kind: "button"))], states: ["Calm", "Storm"], presets: ["Soft", "Hard light"], scene: "Harbor"),
            Project(id: "prj_2", name: "Glass Garden", controls: [], states: [], presets: [], scene: "Garden"),
            Project(id: "prj_3", name: "Tidal", controls: [], states: [], presets: [], scene: "", missing: true),
            Project(id: "prj_4", name: "Paper Birds", controls: [("ctl_21", s("Wind", 0.4)), ("ctl_22", Control(label: "Flock", kind: "button"))], states: [], presets: [], scene: "Sky"),
            Project(id: "prj_5", name: "Last Train", controls: [("ctl_31", s("Speed", 0.8))], states: [], presets: [], scene: "Platform", song: false),
        ]
        entries = [("ent_1", "you", nil, "The lamp is too sharp. Spread it, and let the fog breathe with the bass.", 0), ("ent_2", "orchestrator", nil, "The lamp is wider now and has no hard edge. The fog thickens on each bass note.", 0)]
        open(0)
        for p in partPermissions.keys { changed[p] = 1 }
    }
    func open(_ i: Int) { current = i; controls = Dictionary(uniqueKeysWithValues: projects[i].controls); order = projects[i].controls.map(\.0); scene = projects[i].scene; playing = "stopped"; at = 0; unsaved = false; neverSaved = false; inputOpen = inputOpen && !projects[i].song ? true : inputOpen }

    // MARK: time
    var position: Double { playing == "playing" && window == "open" ? (at + now - atClock).truncatingRemainder(dividingBy: length) : at }
    func settle() { at = position; atClock = now }
    private var lastHeld = "", lastDrift = 0.0, lastPerf = 0.0
    /// Ten times a second.
    func tick() {
        if let l = loading, now >= l.ends { loading = nil; open(l.index); touch("project", "controls", "transport", "set_list", by: .some(nil)) }
        let t = later.filter { $0.0 <= now }; later.removeAll { $0.0 <= now }; t.forEach { $0.1() }
        let h = order.map { controls[$0]!.holder(now)?.name ?? "-" }.joined(separator: "|")
        if h != lastHeld { lastHeld = h; touch("controls") }
        if now - lastDrift > 5, playing == "playing" { lastDrift = now; settle(); touch("transport") }
        if now - lastPerf > 1 { lastPerf = now; touch("performance") }
    }

    // MARK: the parts, as one device sees them
    func part(_ name: String, for device: Device, writingOpen: Bool, connected: [(Device, String)]) -> JSON? {
        func o(_ v: [String: JSON?]) -> JSON { .object(v.compactMapValues { $0 }) }
        func who(_ m: Mover) -> JSON { m.device == nil ? ["who": "mac"] : m.device == device.id ? ["who": "you"] : ["who": "other", "name": .string(m.name)] }
        switch name {
        case "app": return o(["version": "1.2.0", "window": .string(window), "wait": agentWorking ? "agent_working" : takePlaying ? "take_playing" : nil])
        case "access":
            return o(["can": .array(device.can.map { .string($0) }), "prompt_ends": device.promptEnds.map { .number($0) }, "prompt_open_until": writingOpen ? .number(device.openUntil * 1000).rounded : nil])
        case "project":
            let p = projects[current]
            func named(_ n: [String], _ k: String) -> JSON { .array(n.enumerated().map { ["id": .string("\(k)_\($0.offset + 1)"), "name": .string($0.element)] }) }
            return o(["id": .string(p.id), "name": .string(p.name), "unsaved": .bool(unsaved), "scene": .string(scene), "states": named(p.states, "sta"), "presets": named(p.presets, "pre"),
                      "loading": loading.map { ["id": .string(projects[$0.index].id), "name": .string(projects[$0.index].name)] }, "load_error": loadError.map { ["name": .string($0.0), "say": .string($0.1)] }])
        case "show": return o(["on": .bool(showSince != nil), "since": showSince.map { .number(Double($0)) }, "mac_asks": macAsks.map { .string($0) }])
        case "projection": return o(["on": .bool(projecting), "display": .string(display), "found": .bool(displayFound)])
        case "set_list": return ["items": .array(projects.map { ["id": .string($0.id), "name": .string($0.name), "state": $0.missing ? "missing" : "ready"] }), "current": .string(projects[current].id)]
        case "transport": return o(["state": .string(playing), "at": .number((position * 1000).rounded() / 1000), "clock": .number(Double(clock)), "length": .number(length), "loop": true])
        case "controls":
            var c: Obj = [:]
            for (n, id) in order.enumerated() {
                let k = controls[id]!
                c[id] = o(["pos": .number(Double(n)), "label": .string(k.label), "kind": .string(k.kind), "value": .number(k.value), "min": k.kind == "slider" ? .number(k.min) : nil, "max": k.kind == "slider" ? .number(k.max) : nil,
                           "digits": k.kind == "slider" ? .number(Double(k.digits)) : nil, "choices": k.kind == "choices" ? .array(k.choices.map { ["name": .string($0.0), "value": .number($0.1)] }) : nil,
                           "by": k.mover.map(who), "held": k.holder(now).map(who)])
            }
            return .object(c)
        case "audio": return o(["source": soundIsInput ? "input" : projects[current].song ? "song" : "none", "input": "Studio interface", "input_open": .bool(inputOpen), "channels": 2, "tempo": .number(tempo), "latency_ms": 18])
        case "midi": return ["devices": [["name": "Pad controller", "on": true]], "last": 0, "clock_in": false]
        case "camera": return ["name": "Main", "position": [0, 2.5, 14], "fov": 42]
        case "performance":
            let w = sin(now / 7)
            return ["fps": .number((600 + 10 * w).rounded() / 10), "frame_ms": .number((158 - 3 * w).rounded() / 10), "gpu_ms": 6.2, "dropped": 0, "even": 99, "longest_ms": 17, "memory_mb": 2140, "cpu": 38, "width": 3840, "height": 2160, "quality": "High"]
        case "devices": return ["items": .array(connected.map { d, l in ["name": .string(d.name), "kind": .string(d.kind), "link": .string(l), "you": .bool(d.id == device.id)] })]
        case "conversation":
            guard writingOpen else { return nil }
            var e: Obj = [:]
            for (n, x) in entries.enumerated().suffix(30) { e[x.id] = o(["n": .number(Double(n)), "who": .string(x.who), "name": x.name.map { .string($0) }, "text": .string(x.text), "time": .number(Double(x.time)), "pictures": x.id == "ent_2" ? ["pic_1"] : nil]) }
            return o(["working": .bool(orchestratorWorking), "entries": .object(e), "question": question.map { .object($0) }])
        case "messages": return ["waiting": .number(Double(waiting.filter { $0.state == "waiting" }.count))]
        default: return nil
        }
    }
    func from(_ w: Waiting) -> JSON { .object(["name": .string(w.name), "known": .bool(w.signer != nil)].merging(w.signer.map { ["signer": .string($0)] } ?? [:]) { $1 }) }

    // MARK: the look before a show
    func look(input: Bool) -> (checks: [JSON], blocked: Bool, facts: String) {
        var c: [JSON] = [], blocked = false
        func add(_ what: String, _ state: String, _ say: String, _ name: String? = nil) {
            var x: Obj = ["what": .string(what), "state": .string(state), "say": .string(say)]; if let name { x["name"] = .string(name) }
            c.append(.object(x)); if state == "blocker" { blocked = true }
        }
        add("project", unsaved ? "warning" : "ok", neverSaved ? "Never saved" : unsaved ? "Unsaved" : "Saved", projects[current].name)
        add("display", displayFound ? "ok" : "warning", displayFound ? display : "\(display) not found", display)
        if input { add("sound", inputOpen ? "ok" : "blocker", inputOpen ? "Studio interface" : "Input not open") } else { add("sound", "ok", "The song") }
        add("agent", agentWorking ? "blocker" : "ok", agentWorking ? "Working" : "Not working")
        add("renders", "ok", "None")
        if window != "open" { add("window", "blocker", "Minimized") }
        return (c, blocked, "\(current)|\(unsaved)|\(neverSaved)|\(displayFound)|\(input && inputOpen)|\(agentWorking)|\(window)")
    }
}
extension JSON { var rounded: JSON { if case .number(let n) = self { return .number(n.rounded()) }; return self } }
