// The listener, pairing, login and the connections. Everything runs on one queue.
import CryptoKit
import Foundation
import Network
import RemoteContract

struct Settings {
    var host = "127.0.0.1", port: UInt16 = 0, allow = false, off: Set<String> = [], on: Set<String> = [], link = "local", slow = false, keep: URL?, announce = false, codeSeconds = 120.0
    var macName = "Studio Mac"
}

final class Server {
    let queue = DispatchQueue(label: "standin"), world = World()
    var settings: Settings, identity: Identity, devices: [String: Device] = [:], sessions: [Session] = []
    var code: (secret: Data, ends: Double, wrong: Int)?
    var fails: [Double] = [], pause = 0.0, pausedUntil = -1e9
    var listener: NWListener!, port: UInt16 = 0
    var inbox: [Waiting] = []
    struct Waiting { let session: Session, device: Device, id: String, name: String, args: JSON, came: Double, ends: Double, seen: Int?, quiet: Bool }
    private var saving: (ends: Double, w: Waiting, then: () -> Result)? // a save on its way; its command gets its answer after it

    init(_ s: Settings) { settings = s; identity = Identity(); loadKept() }

    func start() throws {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, sec_identity_create(identity.secIdentity)!)
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv13)
        let tcp = NWProtocolTCP.Options(); tcp.noDelay = true
        let p = NWParameters(tls: tls, tcp: tcp)
        let ws = NWProtocolWebSocket.Options(); ws.autoReplyPing = true; ws.maximumMessageSize = 65536
        ws.setClientRequestHandler(queue) { offered, _ in
            offered.contains(webSocketProtocol) ? .init(status: .accept, subprotocol: webSocketProtocol) : .init(status: .reject, subprotocol: nil)
        }
        p.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        p.allowLocalEndpointReuse = true
        p.requiredLocalEndpoint = .hostPort(host: .init(settings.host), port: .init(rawValue: settings.port) ?? .any)
        listener = try NWListener(using: p)
        if settings.announce {
            listener.service = NWListener.Service(name: identity.macID, type: bonjourType, txtRecord: NWTXTRecord(["v": "1", "id": identity.macID]))
        }
        listener.newConnectionHandler = { [unowned self] c in
            let s = Session(self, c); sessions.append(s); s.start()
        }
        listener.stateUpdateHandler = { [unowned self] s in
            if case .ready = s { port = listener.port!.rawValue; say("PORT \(port)"); newCode() }
            if case .failed(let e) = s { say("The listener failed: \(e)"); exit(1) }
        }
        listener.start(queue: queue)
        let t = DispatchSource.makeTimerSource(queue: queue); t.schedule(deadline: .now(), repeating: 0.05); t.setEventHandler { [unowned self] in tick() }; t.resume(); timer = t
    }
    private var timer: DispatchSourceTimer?, beat = 0
    func say(_ s: String) { print(s); fflush(stdout) }

    func newCode() {
        code = (Data.random(16), world.now + settings.codeSeconds, 0)
        say("CODE " + PairingCode(fingerprint: identity.fingerprint, secret: code!.secret, mac: identity.macID, name: settings.macName, port: port, hosts: [settings.host]).text)
    }
    private func tick() {
        beat += 1
        if !busy { if beat % 2 == 0 { world.tick() }; drain() }
        for d in devices.values where d.promptEnds.map({ $0 < Date().timeIntervalSince1970 }) == true { allow(d, "prompt", false) }
        for s in sessions { s.tick() }
    }
    var busy: Bool { world.now < world.busyUntil }

    // MARK: failures
    func failed() {
        let n = world.now; fails = fails.filter { n - $0 < 60 } + [n]
        if fails.count > 5 { pause = min(max(pause * 2, 2), 60); pausedUntil = n + pause }
    }

    // MARK: devices
    func allow(_ d: Device, _ p: String, _ on: Bool) {
        if p == "watch" { return }
        d.can = partOrder.filter { $0 == p ? on : d.can.contains($0) }
        if p == "prompt" { d.promptEnds = on ? (Date().timeIntervalSince1970 + 8 * 3600).rounded() : nil; if !on { d.openUntil = -1 } }
        world.touch("access", "conversation", "messages"); d.permissionSeq = world.seq
        if !on, p == "control" { release(d) }
        keep()
    }
    let partOrder = ["watch", "control", "show", "prompt", "approve"]
    func remove(_ d: Device) { devices[d.id] = nil; release(d); for s in sessions where s.device === d { s.bye("removed") }; keep() }
    /// Every button this device holds goes up.
    func release(_ d: Device) {
        var any = false
        for (k, c) in world.controls where c.pressed && c.mover?.device == d.id { world.controls[k]!.pressed = false; world.controls[k]!.value = 0; world.controls[k]!.movedAt = -1e9; any = true; say("RELEASED \(c.label)") }
        if any { world.touch("controls") }
    }

    // MARK: kept between runs, only with --keep (a TEST identity in a plain file; the real AV Gen seals it)
    private struct Kept: Codable { var testKey: Data, macID: String, devices: [D]; struct D: Codable { var id, name, kind: String; var key: Data; var faceKey: Data?; var can: [String] } }
    func keep() {
        guard let u = settings.keep else { return }
        let k = Kept(testKey: identity.key.rawRepresentation, macID: identity.macID, devices: devices.values.map { .init(id: $0.id, name: $0.name, kind: $0.kind, key: $0.key, faceKey: $0.faceKey, can: $0.can) })
        try? JSONEncoder().encode(k).write(to: u, options: .atomic); chmod(u.path, 0o600)
    }
    private func loadKept() {
        guard let u = settings.keep, let d = try? Data(contentsOf: u), let k = try? JSONDecoder().decode(Kept.self, from: d), let key = try? P256.Signing.PrivateKey(rawRepresentation: k.testKey) else { return }
        identity = Identity(key: key, macID: k.macID)
        for x in k.devices { let v = Device(id: x.id, name: x.name, kind: x.kind, key: x.key, faceKey: x.faceKey); v.can = x.can; if x.can.contains("prompt") { v.promptEnds = Date().timeIntervalSince1970 + 8 * 3600 }; devices[v.id] = v }
    }

    // MARK: commands
    func receive(_ s: Session, _ d: Device, _ m: JSON) {
        let n = world.now
        guard let id = m["id"]?.string, id.utf8.count <= 40, !id.isEmpty, id.utf8.allSatisfy({ ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) || $0 == 45 || $0 == 95 }), let name = m["name"]?.string, let args = m["args"], args.object != nil else { s.bye("bad_message"); return }
        d.tokens = min(200, d.tokens + (n - d.tokensAt) * 100); d.tokensAt = n
        if d.tokens < 1 { s.no(id, "too_fast", retry: 200); return }
        d.tokens -= 1
        d.answers = d.answers.filter { n - $0.value.time < 120 }
        let what = name + args.text
        if let a = d.answers[id] { // the same command again: its first answer, and nothing runs
            if a.what != what { s.no(id, "id_reused") } else if let x = a.answer { s.send(x) }
            return
        }
        d.answers[id] = (what, nil, n)
        guard let rule = commandRules[name] else { answer(s, d, id, no: "unknown_command"); return }
        guard rule.permissions.contains(where: d.can.contains) else { answer(s, d, id, no: "not_allowed"); return }
        for r in rule.required where args[r] == nil { answer(s, d, id, no: "bad_args"); return }
        let seen = m["seen"]?.int
        if rule.needsSeen && seen == nil { answer(s, d, id, no: "bad_args"); return }
        if let t = m["ttl"], t.int == nil || t.int! < 50 || t.int! > 10000 { answer(s, d, id, no: "bad_args"); return }
        if let t = m["age"], t.int == nil || t.int! < 0 { answer(s, d, id, no: "bad_args"); return }
        let ttl = Double(m["ttl"]?.int ?? rule.defaultTTL) - Double(m["age"]?.int ?? 0)
        if ttl <= 0 { answer(s, d, id, no: "expired"); return }
        if inbox.count >= 256 { answer(s, d, id, no: "busy"); return }
        let w = Waiting(session: s, device: d, id: id, name: name, args: args, came: n, ends: n + ttl / 1000, seen: seen, quiet: m["quiet"]?.bool ?? false)
        if name == "control.set", let i = inbox.firstIndex(where: { $0.name == name && $0.device === d && $0.args["id"] == args["id"] }) {
            let old = inbox[i]; inbox[i] = w // a newer value takes the waiting one's place
            answer(s, d, old.id, done: nil, quiet: old.quiet, replaced: true)
        } else { inbox.append(w) }
        if !busy { drain() }
    }
    private func drain() {
        if let x = saving, world.now >= x.ends { saving = nil; reply(x.w, x.then()) }
        while !inbox.isEmpty {
            let w = inbox.removeFirst(), d = w.device
            let s = sessions.first { $0.device === d && !$0.ended } ?? w.session
            if world.now > w.ends { answer(s, d, w.id, no: "expired"); continue }
            guard commandRules[w.name]!.permissions.contains(where: d.can.contains) else { answer(s, d, w.id, no: "not_allowed"); continue }
            reply(w, run(w, s))
        }
    }
    private func reply(_ w: Waiting, _ r: Result) {
        let d = w.device, s = sessions.first { $0.device === d && !$0.ended } ?? w.session
        switch r {
        case .done(let x): answer(s, d, w.id, done: x, quiet: w.quiet)
        case .no(let y, let name, let retry): answer(s, d, w.id, no: y, name: name, retry: retry)
        case .failed(let say): answer(s, d, w.id, no: "failed", say: say)
        case .later: break
        }
    }
    /// Saves the open project, which may take a while, and goes on only if that worked.
    private func save(_ w: Waiting, _ then: @escaping () -> Result) -> Result {
        let v = world
        if v.neverSaved { return .failed("This project was never saved. Save it at the Mac first.") }
        let end: () -> Result = {
            if v.saveFails { return .failed("The project could not be saved.") }
            v.unsaved = false; v.touch("project")
            guard commandRules[w.name]!.permissions.contains(where: w.device.can.contains) else { return .no("not_allowed") }
            return then()
        }
        if v.saveSeconds <= 0 { return end() }
        saving = (v.now + v.saveSeconds, w, end); return .later
    }
    private func answer(_ s: Session, _ d: Device, _ id: String, no why: String, name: String? = nil, retry: Int? = nil, say: String? = nil) {
        let m = Session.refusal(id, why, name: name, retry: retry, say: say); d.answers[id]?.answer = m; s.send(m)
    }
    private func answer(_ s: Session, _ d: Device, _ id: String, done x: JSON?, quiet: Bool, replaced: Bool = false) {
        var o: Obj = ["t": "done", "id": .string(id), "seq": .number(Double(world.seq))]
        if let x { o["data"] = x }; if replaced { o["replaced"] = true }
        d.answers[id]?.answer = .object(o); if !quiet { s.send(.object(o)) }
    }

    enum Result { case done(JSON?), no(String, String?, Int?), failed(String), later; static func no(_ w: String) -> Result { .no(w, nil, nil) }; static var ok: Result { .done(nil) } }

    private func run(_ w: Waiting, _ s: Session) -> Result {
        let d = w.device, a = w.args, me = Mover(device: d.id, name: d.name), v = world
        func changed(_ parts: String...) -> Bool { parts.contains { v.changedByAnother($0, since: w.seen ?? 0, than: d.id) } }
        if v.loading != nil && w.name != "open.cancel" && w.name != "show.stop" && w.name != "projection.stop" { return .no("loading") }
        if saving != nil && ["cue", "cue.next", "cue.previous", "show.prepare", "show.start"].contains(w.name) { return .no("busy") }
        let held = ["play", "pause", "stop", "seek", "control.set", "control.press", "scene_state.go", "preset.recall", "cue", "cue.next", "cue.previous"]
        if held.contains(w.name) { if v.agentWorking { return .no("agent_working") }; if v.takePlaying { return .no("take_playing") } }
        switch w.name {
        case "play":
            if changed("transport") { return .no("changed") }
            if v.window != "open" { return .no("minimised") }
            v.settle(); v.playing = "playing"; v.touch("transport", by: d.id); return .ok
        case "pause": if v.playing == "playing" { v.settle(); v.playing = "paused"; v.touch("transport", by: d.id) }; return .ok
        case "stop": v.playing = "stopped"; v.at = 0; v.atClock = v.now; v.touch("transport", by: d.id); return .ok
        case "seek":
            guard let t = a["at"]?.number else { return .no("bad_args") }
            guard t >= 0, t <= v.length else { return .no("bad_value") }
            v.at = t; v.atClock = v.now; v.touch("transport", by: d.id); return .ok
        case "control.set", "control.press", "control.release":
            guard let id = a["id"]?.string else { return .no("bad_args") }
            guard var c = v.controls[id] else { return .no("unknown_id") }
            if (c.kind == "button") != (w.name != "control.set") { return .no("wrong_kind") }
            if w.name == "control.release" { if c.pressed && c.mover == me { c.pressed = false; c.value = 0; c.movedAt = -1e9; v.controls[id] = c; v.touch("controls") }; return .ok }
            if c.heldAtMac { return .no("held_at_mac") }
            if let h = c.holder(v.now), h.device != d.id { return .no("held_by_device", h.name, nil) }
            if w.name == "control.press" { c.pressed = true; c.value = 1; if id == "ctl_7" { let k = v.controls["ctl_4"]!, i = k.choices.firstIndex { $0.1 == k.value } ?? 0; v.controls["ctl_4"]!.value = k.choices[(i + 1) % k.choices.count].1 } }
            else {
                guard let x = a["value"]?.number else { return .no("bad_args") }
                switch c.kind {
                case "slider": guard x >= c.min && x <= c.max else { return .no("bad_value") }
                case "switch": guard x == 0 || x == 1 else { return .no("bad_value") }
                default: guard c.choices.contains(where: { $0.1 == x }) else { return .no("bad_value") }
                }
                c.value = x
            }
            c.mover = me; c.movedAt = v.now; v.controls[id] = c; if v.showSince != nil { v.movedInShow = true }; v.touch("controls"); return .ok
        case "scene_state.go":
            guard let n = index(a, "sta"), v.projects[v.current].states.indices.contains(n) else { return .no("unknown_id") }
            v.scene = v.projects[v.current].states[n]; v.touch("project"); return .ok
        case "preset.recall":
            guard let n = index(a, "pre"), v.projects[v.current].presets.indices.contains(n) else { return .no("unknown_id") }
            if v.controls["ctl_1"] != nil { v.controls["ctl_1"]!.value = n == 0 ? 0.25 : 0.9; v.touch("controls") }; return .ok
        case "cue", "cue.next", "cue.previous":
            if changed("project") { return .no("changed") }
            let to: Int
            if w.name == "cue" { guard let i = v.projects.firstIndex(where: { $0.id == a["id"]?.string }) else { return .no("unknown_id") }; to = i }
            else { to = v.current + (w.name == "cue.next" ? 1 : -1); guard v.projects.indices.contains(to) else { return .no("end_of_list") } }
            if v.projects[to].missing { return .no("missing_file") }
            func load() -> Result { v.loadError = nil; v.loading = (to, v.now + v.loadSeconds); v.touch("project", by: d.id); return .ok }
            if v.unsaved {
                if v.showSince != nil { return .no("unsaved_in_show") }
                guard a["unsaved"]?.string == "save" else { return .no("unsaved") }
                return save(w) { load() }
            }
            return load()
        case "open.cancel": if v.loading != nil { v.loading = nil; v.touch("project", by: d.id) }; return .ok
        case "show.prepare":
            if v.showSince != nil { return .no("show_on") }
            if let x = a["sound"], x.string != "song" && x.string != "input" { return .no("bad_args") }
            let song = v.projects[v.current].song, input = a["sound"]?.string.map { $0 == "input" } ?? (v.soundIsInput || !song)
            let l = v.look(input: input || !song), id = "tkt_" + Data.random(6).base64url
            v.ticket = (id, v.now + 15, l.facts, l.blocked, input || !song)
            return .done(["ticket": .string(id), "ready": .bool(!l.blocked), "ends_ms": 15000, "sound": input || !song ? "input" : "song", "can_use_song": .bool(song), "unsaved": .bool(v.unsaved), "can_save": .bool(!v.neverSaved), "checks": .array(l.checks)])
        case "show.start":
            if v.showSince != nil { return .no("show_on") }
            guard let t = v.ticket, t.id == a["ticket"]?.string, w.came < t.ends else { return .no("ticket_over") }
            v.ticket = nil
            if changed("show") { return .no("changed") }
            let l = v.look(input: t.input)
            if l.facts != t.facts { return .no("changed") }
            if l.blocked { return .no("not_ready") }
            func start() -> Result {
                if v.look(input: t.input).blocked { return .no("not_ready") } // a save may have taken a while
                if v.viewFails { return .failed("The view can't change to Full.") }
                v.showSince = v.clock; v.soundIsInput = t.input; v.movedInShow = false; v.macAsks = nil; v.touch("show", "audio", by: d.id); return .ok
            }
            if !v.unsaved { return start() }
            guard let wish = a["save"]?.bool else { return .no("unsaved") } // never a silent start with unsaved work
            return wish ? save(w, start) : start()
        case "show.stop":
            if v.showSince == nil { return .no("show_off") }
            v.showSince = nil; v.playing = "stopped"; v.at = 0; if v.movedInShow { v.macAsks = "Keep the values?" }; v.touch("show", "transport", by: d.id); return .ok
        case "projection.start":
            if changed("projection") { return .no("changed") }
            if !v.displayFound { return .no("display_missing", v.display, nil) }
            v.projecting = true; v.touch("projection", by: d.id); return .ok
        case "projection.stop": if v.projecting { v.projecting = false; v.touch("projection", by: d.id) }; return .ok
        case "face.challenge":
            if d.faceKey == nil { return .no("no_face_key") }
            let c = Data.random(32); s.challenge = (c, v.now + 60); return .done(["challenge": .string(c.base64url), "ends_ms": 60000])
        case "prompt.unlock":
            if let n = faceFault(s, d, a, { unlockBytes(s.values!, challenge: $0, device: d.id) }) { return .no(n) }
            d.openUntil = v.now + 600; v.touch("access", "conversation"); return .done(["open_ms": 600000])
        case "prompt.lock": d.openUntil = -1; v.touch("access", "conversation"); return .ok
        case _ where w.name.hasPrefix("prompt.") || w.name == "picture.get":
            if d.openUntil < v.now { return .no("locked") }
            return prompt(w, s)
        case "door.list":
            func item(_ x: RemoteStandInMessage) -> JSON { ["id": .string(x.id), "from": v.from(x), "state": .string(x.state), "received": .number(Double(x.received))] }
            return .done(["waiting": .array(v.waiting.filter { $0.state == "waiting" }.map(item)), "earlier": .array(v.waiting.filter { $0.state != "waiting" }.suffix(20).map(item))])
        default: // door.read, .approve, .decline, .block
            guard let i = v.waiting.firstIndex(where: { $0.id == a["id"]?.string }) else { return .no("unknown_id") }
            let x = v.waiting[i]
            if w.name == "door.read" {
                d.read.insert(x.id)
                return .done(["id": .string(x.id), "text": .string(x.text), "hash": .string(textHash(x.text).base64url), "from": v.from(x), "received": .number(Double(x.received)),
                              "hidden": .array(hiddenCharacters(in: x.text).map { ["at": .number(Double($0.at)), "length": 1, "name": .string($0.name), "code": .string($0.code)] })])
            }
            if w.name == "door.block" { v.blocked.insert(x.name); for k in v.waiting.indices where v.waiting[k].name == x.name && v.waiting[k].state == "waiting" { v.waiting[k].state = "declined" }; v.touch("messages"); return .ok }
            if x.state != "waiting" { return .no("message_over") }
            if w.name == "door.decline" { v.waiting[i].state = "declined"; v.touch("messages"); return .ok }
            if !d.read.contains(x.id) { return .no("not_read") }
            let h = textHash(x.text)
            if a["hash"]?.string != h.base64url { return .no("hash_mismatch") }
            if let n = faceFault(s, d, a, { approvalBytes(s.values!, challenge: $0, device: d.id, message: x.id, textHash: h) }) { return .no(n) }
            v.waiting[i].state = "approved"; v.touch("messages"); say("APPROVED \(x.name)")
            v.later.append((v.now + 1, { [unowned self] in if let k = v.waiting.firstIndex(where: { $0.id == x.id }) { v.waiting[k].state = "sent" }; entry("program", x.text, name: x.name) }))
            return .ok
        }
    }
    private func index(_ a: JSON, _ k: String) -> Int? { guard let s = a["id"]?.string, s.hasPrefix(k + "_"), let n = Int(s.dropFirst(k.count + 1)) else { return nil }; return n - 1 }
    private func faceFault(_ s: Session, _ d: Device, _ a: JSON, _ bytes: (Data) -> Data) -> String? {
        guard let k = d.faceKey else { return "no_face_key" }
        guard let c = s.challenge, c.ends > world.now else { return "no_challenge" }
        s.challenge = nil // good once, also when the signature is wrong
        guard let g = a["sig"]?.string.flatMap({ Data(base64url: $0) }), signatureIsRight(g, bytes(c.value), publicKey: k) else { return "bad_signature" }
        return nil
    }
    func entry(_ who: String, _ text: String, name: String? = nil) { world.entries.append(("ent_\(world.entries.count + 1)", who, name, text, world.clock)); world.touch("conversation") }
    private func prompt(_ w: Waiting, _ s: Session) -> Result {
        let d = w.device, v = world, a = w.args
        switch w.name {
        case "prompt.send":
            guard let t = a["text"]?.string, !t.isEmpty, t.unicodeScalars.count <= 4000 else { return .no("bad_args") }
            if v.now - d.lastPrompt < 5 { return .no("too_soon", nil, Int((5 - (v.now - d.lastPrompt)) * 1000)) }
            if d.promptsToday >= 60 { return .no("daily_limit") }
            d.lastPrompt = v.now; d.promptsToday += 1; entry("you", t); v.orchestratorWorking = true
            v.later.append((v.now + 1.5, { [unowned self] in v.orchestratorWorking = false; entry("orchestrator", "Done. This is the stand-in: nothing was changed.") })); return .ok
        case "prompt.stop": v.orchestratorWorking = false; v.later.removeAll(); v.touch("conversation"); return .ok
        case "prompt.answer":
            guard let q = v.question, q["id"] == a["question"] else { return .no("question_over") }
            if q["mac_only"]?.bool == true { return .no("mac_only") }
            if let o = a["option"]?.string {
                guard let x = q["options"]?.array?.first(where: { $0["id"]?.string == o }) else { return .no("bad_value") }
                if x["mac_only"]?.bool == true { return .no("mac_only") }
                v.question = nil; entry("you", x["text"]!.string!)
            } else if let t = a["text"]?.string, q["words"]?.bool == true { v.question = nil; entry("you", t) } else { return .no("bad_value") }
            return .ok
        default: // picture.get
            guard a["id"]?.string == "pic_1" else { return .no("unknown_id") }
            let p = madeUpPicture(), n = s.sendPicture(p)
            return .done(["transfer": .number(Double(n)), "bytes": .number(Double(p.count)), "type": "image/jpeg", "hash": .string(textHash(data: p).base64url)])
        }
    }
}
typealias RemoteStandInMessage = Waiting
func textHash(data: Data) -> Data { Data(SHA256.hash(data: data)) }
