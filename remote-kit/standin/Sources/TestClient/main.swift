// swift run testclient [--record <folder>] : starts stand-ins of its own on 127.0.0.1 and goes through the contract.
// Exit code 0: everything was as the contract says.
import CryptoKit
import Foundation
import Network
@_spi(Testing) import RemoteContract

setvbuf(stdout, nil, _IOLBF, 0)
if let i = CommandLine.arguments.firstIndex(of: "--record"), CommandLine.arguments.count > i + 1 { recordings = URL(fileURLWithPath: CommandLine.arguments[i + 1]); try! FileManager.default.createDirectory(at: recordings!, withIntermediateDirectories: true) }

/// A stand-in with one phone that is paired and logged in.
func ready(_ args: [String] = [], _ name: String = "Ana's iPhone") -> (StandIn, Phone) {
    let m = args.isEmpty ? StandIn("--allow") : args.count == 2 ? StandIn("--allow", args[0], args[1]) : args.count == 4 ? StandIn("--allow", args[0], args[1], args[2], args[3]) : StandIn("--allow", args[0], args[1], args[2], args[3], args[4], args[5])
    let p = Phone(name, m.code()); join(p); return (m, p)
}
func join(_ p: Phone) { p.connect(); p.send(p.pairMessage()); p.paired(p.wait("paired")); p.login(); _ = p.until { $0.parts["app"] != nil } }

heading("Pairing and login")
do {
    let m = StandIn(), p = Phone("Ana's iPhone", m.code())
    p.connect(fingerprint: Data(repeating: 7, count: 32)); check("another fingerprint: the phone stops before it says anything", p.end == .notTheMac)
    p.startRecord()
    let h = p.connect(); check("hello offers version 1", h?["v"]?.array == [1]); if h == nil { print("no hello: \(String(describing: p.end))"); exit(1) }
    p.send(p.pairMessage()); check("the Mac asks its owner", p.wait("pairing") != nil && m.line("ASK ") != nil)
    check("nothing else before Allow", p.wait("paired", 0.5) == nil)
    m.type("allow"); p.paired(p.wait("paired")); check("paired after Allow", p.device != nil)
    let w = p.login(); check("login on the same connection", w?["can"]?.array == ["watch", "control"] && w?["resumed"] == false)
    check("the whole state follows by itself", p.until { $0.parts.count == 13 } && p.look { $0.parts["conversation"] == nil && $0.parts["messages"] == nil })
    p.stopRecord("pairing")
    let old = p.values!
    p.startRecord(); p.connect(); p.login(); _ = p.until { $0.seq > 0 }; Thread.sleep(forTimeInterval: 0.3); p.stopRecord("login")
    p.connect(); p.send(p.loginMessage(with: old)); expect("a login signed for another connection", p.wait("bye"), "bad_signature")
    p.connect(); p.send(p.loginMessage(device: "d_AAAAAAAAAAAAAAAAAAAAAA")); expect("a device the Mac doesn't know", p.wait("bye"), "unknown_device")
    let q = Phone("Ben's iPad", p.code); q.connect(); q.send(q.pairMessage()); expect("a code that was used", q.wait("bye"), "code_over")
    q.code = m.newCode(); q.connect(); q.startRecord(); q.send(q.pairMessage(secret: Data(repeating: 1, count: 16))); expect("a wrong secret", q.wait("bye"), "bad_proof"); q.stopRecord("bad-proof")
    for _ in 0..<4 { q.connect(); q.send(q.pairMessage(secret: Data(repeating: 1, count: 16))); _ = q.wait("bye") }
    q.connect(); q.send(q.pairMessage()); expect("the right secret after five wrong ones", q.wait("bye"), "code_over")
    q.code = m.newCode(); q.connect(); q.send(q.pairMessage()); _ = q.wait("pairing"); m.type("deny"); expect("Don't allow", q.wait("bye"), "not_allowed")
    q.connect(); q.send(["t": "login", "v": 2, "device": "d_AAAAAAAAAAAAAAAAAAAAAA", "sig": "MAAA"]); expect("another version", q.wait("bye"), "version")
    q.connect(); q.send(["t": "cmd", "id": "c1", "name": "play", "args": [:]]); expect("a command before the login", q.wait("bye"), "bad_message")
    q.connect(); q.link.sendText(Data("{nonsense".utf8)); expect("not JSON", q.wait("bye"), "bad_message")
    q.connect(); q.link.sendText(Data(("{\"t\":\"" + String(repeating: "x", count: 5000) + "\"}").utf8)); expect("5,000 bytes before the login", q.wait("bye"), "too_big")
    q.connect(); expect("five seconds without a login", q.wait("bye", 7), "too_slow")
    m.quit()
    let e = StandIn("--allow", "--code-seconds", "1"), r = Phone("Ana's iPhone", e.code()); Thread.sleep(forTimeInterval: 1.2)
    r.connect(); r.send(r.pairMessage()); expect("a code after its time", r.wait("bye"), "code_over"); e.quit()
    let f = StandIn("--allow"); var all: [Phone] = [Phone("Phone 1", f.code())]; join(all[0])
    for i in 2...4 { all.append(Phone("Phone \(i)", f.newCode())); join(all[i - 1]) }
    let five = Phone("Phone 5", f.newCode()); five.connect(); five.send(five.pairMessage()); five.paired(five.wait("paired")); five.send(five.loginMessage()); expect("a fifth device at the same time", five.wait("bye"), "too_many_connected")
    for i in 6...8 { let x = Phone("Phone \(i)", f.newCode()); x.connect(); x.send(x.pairMessage()); _ = x.wait("paired"); x.link.close() }
    let nine = Phone("Phone 9", f.newCode()); nine.connect(); nine.send(nine.pairMessage()); expect("a ninth device", nine.wait("bye"), "devices_full"); f.quit()
    let t = StandIn("--allow"), s = Phone("Ana's iPhone", t.code()); var last: JSON?
    for _ in 0..<7 where why(last) != "too_many_tries" { s.connect(); if s.end == nil && s.nonce.count == 32 { s.send(s.loginMessage(device: "d_AAAAAAAAAAAAAAAAAAAAAA")) }; last = s.wait("bye") }
    check("six wrong logins: a pause", why(last) == "too_many_tries" && (last?["retry_ms"]?.int ?? 0) > 0); t.quit()
}

heading("The phone's name")
do {
    let m = StandIn("--allow"); func with(_ n: String) -> JSON? { let p = Phone(n, m.newCode()); p.connect(); p.send(p.pairMessage()); let a = p.wait(); let r = a?["t"] == "bye" ? a : p.wait("paired"); p.link.close(); return r }
    _ = m.code(); check("iPhone, as it is filled in", with("iPhone")?["t"] == "paired"); check("a second one with the same name", with("iPhone")?["t"] == "paired")
    check("64 characters", with(String(repeating: "é", count: 64))?["t"] == "paired"); check("letters of any script, and emoji", with("Zoë の iPhone 🎹")?["t"] == "paired")
    expect("65 characters", with(String(repeating: "a", count: 65)), "bad_message"); expect("an empty name", with(""), "bad_message"); m.quit()
}

heading("Waiting for the Local Network question (the waiting is faked)")
do {
    let m = StandIn("--allow"), c = m.code(), q = DispatchQueue(label: "wait"), no = NWConnection.State.waiting(.posix(.EHOSTUNREACH))
    func link(_ patience: Double, port: UInt16? = nil) -> Link { Link(host: .init(c.hosts[0]), port: .init(rawValue: port ?? c.port)!, fingerprint: c.fingerprint, queue: q, patience: patience) }
    final class Seen: @unchecked Sendable { var waits: [Bool] = [], end: Link.End?, hello = false }
    func watch(_ l: Link) -> Seen { let s = Seen(); l.onWaiting = { s.waits.append($0) }; l.onEnd = { s.end = $0 }; l.onMessage = { if $0["t"] == "hello" { s.hello = true } }; return s }
    func until(_ n: Double, _ f: @escaping () -> Bool) -> Bool { let u = Date().addingTimeInterval(n); while !q.sync(execute: f) { if Date() > u { return false }; Thread.sleep(forTimeInterval: 0.02) }; return true }
    let a = link(5), s = watch(a); a.pretend(no, reason: .localNetworkDenied); a.pretend(no, reason: .localNetworkDenied); Thread.sleep(forTimeInterval: 1)
    check("refused while the question is open: still waiting, and the app is told", q.sync { s.end == nil && s.waits == [true, true] })
    a.start(); check("then allowed: the same connection opens and hello comes", until(5) { s.hello }); Thread.sleep(forTimeInterval: 4.5); check("the time limit doesn't end it later", q.sync { s.end == nil }); a.close()
    let b = link(1), t = watch(b); b.pretend(no, reason: .localNetworkDenied); check("never allowed: it ends after its patience as localNetworkDenied", until(3) { t.end == .localNetworkDenied })
    let d = link(1), u = watch(d); d.pretend(no, reason: nil); check("no way there, and no reason given: it waits too", q.sync { true } && until(1) { u.waits == [false] } && q.sync { u.end == nil }); check("and then ends as refused", until(3) { if case .refused = u.end { return true }; return false })
    let e = link(60, port: 1), v = watch(e); e.start(); check("nobody listens there (not faked): it ends at once", until(3) { if case .refused = v.end { return true }; return false }); m.quit()
}

heading("Controls and the transport")
do {
    let (m, p) = ready()
    p.startRecord()
    expect("move a slider", p.cmd("control.set", ["id": "ctl_1", "value": 0.8]), "done")
    check("the state has the value and says it was this device", p.until { $0.parts["controls"]?["ctl_1"]?["value"] == 0.8 && $0.parts["controls"]?["ctl_1"]?["by"]?["who"] == "you" })
    check("it is not held any more a second later", p.until { $0.parts["controls"]?["ctl_1"]?["held"] == nil }); p.stopRecord("control")
    expect("a switch", p.cmd("control.set", ["id": "ctl_5", "value": 0]), "done"); expect("a switch set to 0.5", p.cmd("control.set", ["id": "ctl_5", "value": 0.5]), "bad_value")
    expect("a choice", p.cmd("control.set", ["id": "ctl_4", "value": 1]), "done"); expect("a slider past its end", p.cmd("control.set", ["id": "ctl_1", "value": 1.5]), "bad_value")
    expect("a control that is not there", p.cmd("control.set", ["id": "ctl_99", "value": 0]), "unknown_id"); expect("set on a button", p.cmd("control.set", ["id": "ctl_6", "value": 1]), "wrong_kind")
    expect("press", p.cmd("control.press", ["id": "ctl_6"]), "done"); check("the button is held by this device", p.until { $0.parts["controls"]?["ctl_6"]?["held"]?["who"] == "you" })
    expect("release", p.cmd("control.release", ["id": "ctl_6"]), "done"); expect("release again", p.cmd("control.release", ["id": "ctl_6"]), "done")
    m.type("hold ctl_2"); p.startRecord(); expect("a slider somebody moves at the Mac", p.cmd("control.set", ["id": "ctl_2", "value": 0.5]), "held_at_mac"); p.stopRecord("refusal-held"); m.type("free ctl_2")
    let q = Phone("Ben's iPad", m.newCode()); join(q); q.cmd("control.set", ["id": "ctl_3", "value": 1.5]); let r = p.cmd("control.set", ["id": "ctl_3", "value": 0.5])
    check("a slider another device moves → held_by_device, with its name", why(r) == "held_by_device" && r?["name"] == "Ben's iPad"); check("the state says who", p.until { $0.parts["controls"]?["ctl_3"]?["by"]?["name"] == "Ben's iPad" }); q.link.close()
    for i in 1...4 { p.post("control.set", ["id": "ctl_1", "value": .number(Double(i) / 10)], id: "q\(i)", more: ["quiet": true]) }; p.cmd("control.set", ["id": "ctl_1", "value": 0.5], id: "q5")
    check("quiet moves get no answer; the last one does", p.wait(nil, 0.3) { $0["id"]?.string?.hasPrefix("q") == true } == nil && p.until { $0.parts["controls"]?["ctl_1"]?["value"] == 0.5 })
    expect("a scene state", p.cmd("scene_state.go", ["id": "sta_2"]), "done"); expect("a preset", p.cmd("preset.recall", ["id": "pre_1"]), "done"); expect("a preset that is not there", p.cmd("preset.recall", ["id": "pre_9"]), "unknown_id")
    p.startRecord(); expect("play", p.cmd("play"), "done"); _ = p.until { $0.parts["transport"]?["state"] == "playing" }; p.stopRecord("play")
    Thread.sleep(forTimeInterval: 1); p.send(["t": "ping", "id": "p1"]); let pong = p.wait("pong") { $0["id"] == "p1" }
    let at = p.look { ($0.parts["transport"]!["at"]!.number!, $0.parts["transport"]!["clock"]!.number!) }, now = at.0 + (pong!["clock"]!.number! - at.1) / 1000
    p.cmd("pause"); _ = p.until { $0.parts["transport"]?["state"] == "paused" }; let real = p.look { $0.parts["transport"]!["at"]!.number! }; print("      reckoned \(now), the Mac says \(real)"); check("the phone's reckoned position is right within 0.15 s", abs(p.look { $0.parts["transport"]!["at"]!.number! } - now) < 0.15)
    expect("seek", p.cmd("seek", ["at": 60]), "done"); expect("seek past the end", p.cmd("seek", ["at": 9999]), "bad_value"); expect("seek without at", p.cmd("seek"), "bad_args")
    let before = p.look(\.seq); m.type("mac pause"); _ = p.until { $0.seq > before }; expect("play, decided on an old state", p.cmd("play", seen: before), "changed"); expect("play without seen", p.cmd("play", more: ["seen": "x"]), "bad_args"); expect("play on the new state", p.cmd("play"), "done"); expect("stop", p.cmd("stop"), "done")
    m.type("minimize on"); _ = p.until { $0.parts["app"]?["window"] == "minimised" }; expect("play while minimized", p.cmd("play"), "minimised"); m.type("minimize off")
    m.type("agent on"); expect("while an agent works", p.cmd("control.set", ["id": "ctl_1", "value": 0]), "agent_working"); check("and app.wait says it", p.until { $0.parts["app"]?["wait"] == "agent_working" }); m.type("agent off")
    m.type("take on"); expect("while a take plays", p.cmd("play"), "take_playing"); m.type("take off"); expect("a command nobody knows", p.cmd("control.wiggle"), "unknown_command")
    let one = p.cmd("seek", ["at": 10], id: "once"); p.cmd("seek", ["at": 20]); let two = p.cmd("seek", ["at": 10], id: "once"); check("the same id again: the first answer, and nothing runs", one == two && p.until { $0.parts["transport"]?["at"] == 20 })
    expect("the same id for something else", p.cmd("seek", ["at": 30], id: "once"), "id_reused")
    expect("too old when it came", p.cmd("control.set", ["id": "ctl_1", "value": 0.1], more: ["ttl": 250, "age": 400]), "expired")
    m.type("busy 1"); p.post("control.set", ["id": "ctl_1", "value": 0.1], id: "b1"); p.post("control.set", ["id": "ctl_1", "value": 0.2], id: "b2", more: ["ttl": 3000]); p.post("pause", id: "b3", more: ["ttl": 500])
    p.send(["t": "ping", "id": "p2"]); check("the Mac still answers ping while it is busy", (p.wait("pong", 0.6) { $0["id"] == "p2" }?["busy_ms"]?.int ?? 0) > 0)
    let b1 = p.wait(nil) { $0["id"] == "b1" }, b2 = p.wait(nil) { $0["id"] == "b2" }, b3 = p.wait(nil) { $0["id"] == "b3" }
    check("a newer value takes the waiting one's place", b1?["replaced"] == true && why(b2) == "done"); expect("a command that waited too long", b3, "expired")
    for i in 0..<260 { p.post("pause", id: "f\(i)") }; check("260 commands at once → too_fast", p.wait("no") { $0["why"] == "too_fast" }?["retry_ms"] != nil); Thread.sleep(forTimeInterval: 1); p.forget()
    p.send(["t": "sub", "parts": ["transport", "nonsense"], "rate": 5, "meters": 10, "id": "s1"]); check("another subscription", p.wait("done") { $0["id"] == "s1" } != nil); check("meters come when asked for", p.wait("meters") != nil)
    p.link.sendText(Data("{\"t\":\"wave\"}".utf8)); expect("a kind of message nobody knows", p.wait("bye"), "bad_message"); m.quit()
}

heading("The set list")
do {
    let (m, p) = ready()
    p.startRecord(); expect("open the second project", p.cmd("cue", ["id": "prj_2"]), "done"); check("it is loading", p.until { $0.parts["project"]?["loading"]?["name"] == "Glass Garden" })
    expect("a control while it loads", p.cmd("control.set", ["id": "ctl_1", "value": 0.1]), "loading"); check("then it is open, and the old controls are gone", p.until { $0.parts["project"]?["name"] == "Glass Garden" && $0.parts["project"]?["loading"] == nil && $0.parts["controls"]?.object?.isEmpty == true }); p.stopRecord("cue")
    expect("the next one's file is missing", p.cmd("cue.next"), "missing_file"); expect("back", p.cmd("cue.previous"), "done"); expect("no, stop loading", p.cmd("open.cancel"), "done"); check("the open project stayed", p.until { $0.parts["project"]?["name"] == "Glass Garden" && $0.parts["project"]?["loading"] == nil })
    m.type("loadtime 0.2"); p.cmd("cue", ["id": "prj_1"]); _ = p.until { $0.parts["project"]?["id"] == "prj_1" }; expect("before the first one", p.cmd("cue.previous"), "end_of_list"); expect("a project that is not in the list", p.cmd("cue", ["id": "prj_77"]), "unknown_id")
    m.type("unsaved on"); _ = p.until { $0.parts["project"]?["unsaved"] == true }; p.startRecord(); expect("with unsaved changes", p.cmd("cue", ["id": "prj_4"]), "unsaved"); expect("save and switch", p.cmd("cue", ["id": "prj_4", "unsaved": "save"]), "done"); _ = p.until { $0.parts["project"]?["id"] == "prj_4" }; p.stopRecord("cue-unsaved")
    expect("the next project", p.cmd("cue.next"), "done"); _ = p.until { $0.parts["project"]?["id"] == "prj_5" }
    let s = p.look(\.seq); m.type("mac next"); _ = p.until { $0.parts["project"]?["id"] == "prj_1" }; expect("a cue decided before the Mac changed project", p.cmd("cue.next", seen: s), "changed"); m.quit()
}

heading("The show")
do {
    let (m, p) = ready(["--on", "show"])
    m.type("unsaved on"); p.startRecord(); var t = p.cmd("show.prepare"); check("the look: ready, and the unsaved project is a warning", t?["data"]?["ready"] == true && t?["data"]?["unsaved"] == true)
    expect("start", p.cmd("show.start", ["ticket": t!["data"]!["ticket"]!, "save": true]), "done"); check("it runs, and the project was saved", p.until { $0.parts["show"]?["on"] == true && $0.parts["project"]?["unsaved"] == false }); p.stopRecord("show-start")
    expect("look while it runs", p.cmd("show.prepare"), "show_on"); m.type("unsaved on"); _ = p.until { $0.parts["project"]?["unsaved"] == true }; expect("a cue with unsaved changes during a show", p.cmd("cue.next"), "unsaved_in_show"); m.type("unsaved off")
    expect("project it", p.cmd("projection.start"), "done"); expect("stop projecting", p.cmd("projection.stop"), "done"); p.startRecord(); expect("stop the show", p.cmd("show.stop"), "done"); _ = p.until { $0.parts["show"]?["on"] == false }; p.stopRecord("show-stop"); expect("stop it again", p.cmd("show.stop"), "show_off")
    p.startRecord(); expect("project without a show", p.cmd("projection.start"), "done"); _ = p.until { $0.parts["projection"]?["on"] == true }; expect("stop it without a show", p.cmd("projection.stop"), "done"); _ = p.until { $0.parts["projection"]?["on"] == false }; p.stopRecord("projection-without-show")
    p.cmd("projection.start"); p.cmd("show.start", ["ticket": p.cmd("show.prepare")!["data"]!["ticket"]!]); _ = p.until { $0.parts["show"]?["on"] == true }; p.cmd("control.set", ["id": "ctl_1", "value": 0.4]); p.startRecord(); p.cmd("show.stop")
    check("the show stops, the projection stays, and the Mac asks something", p.until { $0.parts["show"]?["on"] == false && $0.parts["show"]?["mac_asks"] == "Keep the values?" && $0.parts["projection"]?["on"] == true })
    Thread.sleep(forTimeInterval: 1); check("the words stay until it is answered", p.look { $0.parts["show"]?["mac_asks"] != nil }); m.type("answer"); check("answered at the Mac: the words are taken away", p.until { $0.parts["show"]?["mac_asks"] == nil && $0.parts["show"]?["on"] == false }); p.stopRecord("mac-asks"); p.cmd("projection.stop")
    m.type("display off"); _ = p.until { $0.parts["projection"]?["found"] == false }; expect("no display", p.cmd("projection.start"), "display_missing"); m.type("display on")
    t = p.cmd("show.prepare"); m.type("agent on"); expect("something changed after the look", p.cmd("show.start", ["ticket": t!["data"]!["ticket"]!]), "changed"); p.startRecord(); t = p.cmd("show.prepare"); p.stopRecord("show-not-ready"); check("not ready, and why", t?["data"]?["ready"] == false); expect("start anyway", p.cmd("show.start", ["ticket": t!["data"]!["ticket"]!]), "not_ready"); m.type("agent off")
    t = p.cmd("show.prepare"); p.startRecord(); Thread.sleep(forTimeInterval: 15.2); expect("a ticket after 15 seconds", p.cmd("show.start", ["ticket": t!["data"]!["ticket"]!]), "ticket_over"); p.stopRecord("show-ticket-over")
    p.cmd("show.start", ["ticket": p.cmd("show.prepare")!["data"]!["ticket"]!]); p.link.cut(); Thread.sleep(forTimeInterval: 0.5); p.connect(); p.login(); check("the phone is lost: the show goes on", p.until { $0.parts["show"]?["on"] == true }); m.quit()
}

heading("Starting with unsaved work")
do {
    let (m, p) = ready(["--on", "show"])
    func look() -> JSON? { p.cmd("show.prepare")?["data"] }
    func start(_ t: JSON?, _ more: [String: JSON] = [:], seconds: Double = 5) -> JSON? { p.cmd("show.start", .object(["ticket": t?["ticket"] ?? ""].merging(more) { $1 }), more: ["ttl": 5000], seconds: seconds) }
    func off() -> Bool { Thread.sleep(forTimeInterval: 0.3); return p.look { $0.parts["show"]?["on"] == false } }
    var t = look(); check("a saved project: nothing to save, and it could be", t?["unsaved"] == false && t?["can_save"] == true); expect("start without save", start(t), "done"); p.cmd("show.stop")
    m.type("unsaved on"); p.startRecord(); t = look(); check("unsaved, and it can be saved", t?["unsaved"] == true && t?["can_save"] == true); expect("start without a word about the unsaved work", start(t), "unsaved"); check("no show", off())
    expect("the same ticket again", start(t, ["save": true]), "ticket_over"); t = look(); expect("start unsaved, on purpose", start(t, ["save": false]), "done"); check("it runs, and the work is still unsaved", p.until { $0.parts["show"]?["on"] == true && $0.parts["project"]?["unsaved"] == true }); p.stopRecord("show-unsaved"); p.cmd("show.stop")
    m.type("save-fails on"); t = look(); p.startRecord(); let f = start(t, ["save": true]); expect("the save fails", f, "failed"); check("the Mac says why", f?["say"] == "The project could not be saved."); check("no show, and still unsaved", off() && p.look { $0.parts["project"]?["unsaved"] == true }); p.stopRecord("show-save-failed"); m.type("save-fails off")
    m.type("view-fails on"); let g = start(look(), ["save": true]); expect("the view can't change to Full", g, "failed"); check("the Mac says why", g?["say"] == "The view can't change to Full."); check("no show; the save before it stays", off() && p.look { $0.parts["project"]?["unsaved"] == false }); m.type("view-fails off")
    m.type("never-saved on"); p.startRecord(); t = look(); check("never saved: a warning, no blocker, and it can't be saved from here", t?["ready"] == true && t?["unsaved"] == true && t?["can_save"] == false); expect("save it anyway", start(t, ["save": true]), "failed"); check("no show", off())
    expect("a cue that wants to save it", p.cmd("cue", ["id": "prj_4", "unsaved": "save"]), "failed"); check("the project stays", p.look { $0.parts["project"]?["id"] == "prj_1" && $0.parts["project"]?["loading"] == nil })
    expect("start it unsaved", start(look(), ["save": false]), "done"); p.stopRecord("show-never-saved"); p.cmd("show.stop"); m.type("unsaved on"); m.type("never-saved off"); m.type("unsaved on")
    m.type("savetime 4"); t = look(); Thread.sleep(forTimeInterval: 13.5); p.startRecord(); let began = Date(), id = p.post("show.start", ["ticket": t!["ticket"]!, "save": true], more: ["ttl": 1000])
    Thread.sleep(forTimeInterval: 0.5); expect("a cue while it is saved", p.cmd("cue.next", ["unsaved": "save"]), "busy"); check("no show before the save is done", off())
    let z = p.wait(nil, 8) { ($0["t"] == "done" || $0["t"] == "no") && $0["id"]?.string == id }; expect("a slow save: the ticket and the ttl count when the command arrives", z, "done")
    check("the answer came after the save, when the 15 seconds were over", Date().timeIntervalSince(began) > 3.5); check("it runs, and it was saved", p.until { $0.parts["show"]?["on"] == true && $0.parts["project"]?["unsaved"] == false }); p.stopRecord("show-slow-save"); p.cmd("show.stop")
    m.type("unsaved on"); m.type("savetime 1"); let h = p.post("show.start", ["ticket": look()!["ticket"]!, "save": true]); Thread.sleep(forTimeInterval: 0.3); m.type("permission show off"); expect("Start and stop the show is turned off while it is saved", p.wait(nil, 5) { $0["id"]?.string == h }, "not_allowed"); check("no show", off()); m.quit()
}

heading("A lost link")
do {
    let keep = FileManager.default.temporaryDirectory.appendingPathComponent("standin-\(getpid()).json"); defer { try? FileManager.default.removeItem(at: keep) }
    let (m, p) = ready(["--keep", keep.path]); p.cmd("control.press", ["id": "ctl_6"]); p.cmd("seek", ["at": 42], id: "sure")
    _ = p.until { $0.parts["transport"]?["at"] == 42 }; p.startRecord(); m.type("cut"); check("the phone sees the link go", p.ended()); check("the Mac lets go of the held button", m.line("RELEASED Flash", 3) != nil)
    m.type("move ctl_1 0.11"); p.connect(); let w = p.login(resume: true); check("resumed", w?["resumed"] == true); let s = p.wait("state")
    check("only the parts that changed, each whole", s?["full"] == false && s?["parts"]?["controls"] != nil && s?["parts"]?["set_list"] == nil && s?["parts"]?["camera"] == nil); check("the move that was missed is there", p.look { $0.parts["controls"]?["ctl_1"]?["value"] == 0.11 && $0.parts["controls"]?["ctl_6"]?["held"] == nil })
    let a = p.cmd("seek", ["at": 42], id: "sure", more: ["age": 1500]); check("a command sent again after the break: its first answer", why(a) == "done"); p.stopRecord("resume")
    let steady = ["app", "access", "project", "show", "projection", "set_list", "controls", "audio", "midi", "camera"], mine = p.look { s in steady.map { s.parts[$0] } }
    p.state = RemoteState(); p.connect(); p.login(); _ = p.until { $0.seq > 0 }; check("the joined state equals a whole new one", p.look { s in steady.map { s.parts[$0] } } == mine)
    m.type("cut"); _ = p.ended(); m.type("permission control off"); p.connect(); check("a permission changed while away: everything new", p.login(resume: true)?["resumed"] == false); m.type("permission control on")
    _ = p.until { $0.parts["access"]?["can"]?.array?.contains("control") == true }; p.ping = false; p.cmd("control.press", ["id": "ctl_6"]); _ = m.line("RELEASED", 0.1); check("3 seconds of silence: the button goes up", m.line("RELEASED Flash", 4) != nil); expect("10 seconds of silence", p.wait("bye", 9), "quiet"); p.ping = true
    p.connect(); p.login(); let twin = p.link!; let old = p.epoch; p.startRecord(); p.connect(); p.login(); Thread.sleep(forTimeInterval: 0.3); check("the same device connects again: the new one stays", p.cmd("pause") != nil && twin !== p.link); check("the Mac closed the old one (replaced)", m.line("BYE replaced", 1) != nil); p.stopRecord("again")
    m.quit(); _ = p.ended(); let n = StandIn("--keep", keep.path), c = n.code(); p.code = PairingCode(fingerprint: p.code.fingerprint, secret: p.code.secret, mac: c.mac, name: c.name, port: c.port, hosts: c.hosts)
    check("AV Gen started again: the same fingerprint", c.fingerprint == p.code.fingerprint); p.connect(); let z = p.login(resume: true); check("a new epoch, so everything new", z?["resumed"] == false && z?["epoch"]?.string != old)
    n.type("remove"); expect("removed at the Mac", p.wait("bye"), "removed"); p.connect(); p.send(p.loginMessage()); expect("and then", p.wait("bye"), "unknown_device"); n.quit()
    let (o, r) = ready(); o.type("turn-off"); expect("remote access turned off", r.wait("bye"), "off")
    let (o2, r2) = ready(); o2.quit(); expect("AV Gen quits", r2.wait("bye"), "closing")
    let (o3, r3) = ready(["--link", "bluetooth"]); check("the link's name", r3.look { $0.parts["devices"]?["items"]?.array?.first?["link"] == "bluetooth" }); o3.quit()
    let sl = StandIn("--allow", "--slow"), u = Phone("Ana's iPhone", sl.code()); let began = Date(); join(u); let pair = Date().timeIntervalSince(began); let t0 = Date(); expect("a move over a slow line", u.cmd("control.set", ["id": "ctl_1", "value": 0.2]), "done"); print(String(format: "      slow line: pairing to first state %.2f s, a move and its answer %.0f ms", pair, Date().timeIntervalSince(t0) * 1000)); sl.quit()
}

heading("Each permission off")
do {
    let (m, p) = ready(["--on", "show", "--on", "prompt", "--on", "approve"]); let all = ["control", "show", "prompt", "approve"]
    let sample: [String: JSON] = ["control.set": ["id": "ctl_1", "value": 0.2], "control.press": ["id": "ctl_6"], "control.release": ["id": "ctl_6"]]
    func args(_ r: CommandRule) -> JSON { sample[r.name] ?? .object(Dictionary(uniqueKeysWithValues: r.required.map { ($0, $0 == "at" ? 1 : "x") })) }
    for off in all {
        if off == "show" { p.startRecord() }
        m.type("permission \(off) off"); let gone = p.until { $0.parts["access"]?["can"]?.array?.contains(.string(off)) == false }
        if off == "show" { p.cmd("show.stop"); p.stopRecord("permission-off") }
        let hit = commandRules.values.filter { $0.permissions == [off] }.sorted { $0.name < $1.name }, r = hit.map { why(p.cmd($0.name, args($0))) }
        check("\(off) off: the app is told, and all \(hit.count) commands are refused with not_allowed", gone && r.allSatisfy { $0 == "not_allowed" })
        if off == "approve" { check("approve off: part messages is gone", p.until { $0.parts["messages"] == nil }) }
        let others = commandRules.values.filter { !$0.permissions.contains(off) && !["show.start", "show.stop", "cue", "cue.next", "cue.previous"].contains($0.name) }, r2 = others.map { why(p.cmd($0.name, args($0))) }
        check("\(off) off: none of the other \(others.count) is refused for that", !r2.contains("not_allowed")); check("\(off) off: the read-out goes on", p.until { $0.parts["performance"] != nil } && p.wait("state", 3) != nil)
        m.type("permission \(off) on"); _ = p.until { $0.parts["access"]?["can"]?.array?.contains(.string(off)) == true }
    }
    for a in all { m.type("permission \(a) off") }; _ = p.until { $0.parts["access"]?["can"]?.array == ["watch"] }; let r = commandRules.values.map { why(p.cmd($0.name, args($0))) }; check("only Watch left: all \(r.count) commands are refused", r.allSatisfy { $0 == "not_allowed" }); m.quit()
}

heading("Writing to the orchestrator (planned for later)")
do {
    let (m, p) = ready(["--on", "prompt"]); check("no conversation while it is locked", p.look { $0.parts["conversation"] == nil }); expect("write while locked", p.cmd("prompt.send", ["text": "Hello"]), "locked")
    p.startRecord(); let c = p.challenge()!; let sig = p.sign(p.face!, unlockBytes(p.values, challenge: c, device: p.device!)); expect("unlock", p.cmd("prompt.unlock", ["sig": .string(sig)]), "done"); check("the conversation comes", p.until { $0.parts["conversation"]?["entries"]?["ent_1"] != nil })
    expect("write", p.cmd("prompt.send", ["text": "Make the lamp a little warmer."]), "done"); check("the answer comes as state", p.until { ($0.parts["conversation"]?["entries"]?.object?.count ?? 0) == 4 }); p.stopRecord("writing")
    let soon = p.cmd("prompt.send", ["text": "And the fog."]); check("again at once → too_soon, with a time to wait", why(soon) == "too_soon" && soon?["retry_ms"] != nil); expect("the same signature again", p.cmd("prompt.unlock", ["sig": .string(sig)]), "no_challenge")
    let c2 = p.challenge()!; expect("signed with the login key", p.cmd("prompt.unlock", ["sig": .string(p.sign(p.key, unlockBytes(p.values, challenge: c2, device: p.device!)))]), "bad_signature")
    p.startRecord(); m.type("question"); _ = p.until { $0.parts["conversation"]?["question"]?["id"] == "qst_1" }; expect("answer a question", p.cmd("prompt.answer", ["question": "qst_1", "option": "opt_2"]), "done"); expect("answer it again", p.cmd("prompt.answer", ["question": "qst_1", "option": "opt_1"]), "question_over"); p.stopRecord("question")
    m.type("question mac"); expect("a question for the Mac only", p.cmd("prompt.answer", ["question": "qst_2", "option": "opt_2"]), "mac_only")
    p.startRecord(); let d = p.cmd("picture.get", ["id": "pic_1"])?["data"], n = d?["bytes"]?.int ?? 0; p.stopRecord("picture"); var whole = Data(); for x in p.pieces(n) { whole.append(x.dropFirst(8)) }; check("a picture in pieces, whole and right", n > 0 && whole.count == n && Data(SHA256.hash(data: whole)).base64url == d?["hash"]?.string)
    expect("stop what it does", p.cmd("prompt.stop"), "done")
    expect("lock it", p.cmd("prompt.lock"), "done"); check("the conversation is gone", p.until { $0.parts["conversation"] == nil }); m.quit()
    let m2 = StandIn("--allow", "--on", "prompt"), q = Phone("Ben's iPhone", m2.code(), face: false); join(q); expect("a phone that paired without a Face ID key", q.cmd("face.challenge"), "no_face_key"); m2.quit()
}

heading("Approving messages (planned for later)")
do {
    let (m, p) = ready(["--on", "approve"]); p.startRecord(); m.type("message hidden"); check("the phone is told that one waits", p.until { $0.parts["messages"]?["waiting"] == 1 }); let id = p.cmd("door.list")!["data"]!["waiting"]!.array![0]["id"]!
    func approve(_ h: Data, _ id: JSON, key: P256.Signing.PrivateKey? = nil) -> JSON? { let c = p.challenge()!; return p.cmd("door.approve", ["id": id, "hash": .string(h.base64url), "sig": .string(p.sign(key ?? p.face!, approvalBytes(p.values, challenge: c, device: p.device!, message: id.string!, textHash: h)))]) }
    expect("approve before reading it", approve(Data(count: 32), id), "not_read"); let r = p.cmd("door.read", ["id": id])!["data"]!; let h = textHash(r["text"]!.string!)
    check("the phone's own hash of the text equals the Mac's", h.base64url == r["hash"]!.string); check("its own list of hidden characters too", hiddenCharacters(in: r["text"]!.string!).map(\.at) == r["hidden"]!.array!.map { $0["at"]!.int! } && r["hidden"]!.array!.count == 2)
    expect("another text's hash", approve(textHash("something else"), id), "hash_mismatch"); expect("signed with the wrong key", approve(h, id, key: p.key), "bad_signature"); p.stopRecord("approve-wrong")
    p.startRecord(); p.cmd("door.list"); p.cmd("door.read", ["id": id]); expect("approve", approve(h, id), "done"); _ = p.until { $0.parts["messages"]?["waiting"] == 0 }; p.stopRecord("approve"); expect("approve it again", approve(h, id), "message_over")
    m.type("message"); let b = p.cmd("door.list")!["data"]!["waiting"]!.array![0]["id"]!; expect("decline", p.cmd("door.decline", ["id": b]), "done"); m.type("message unknown"); let u = p.cmd("door.list")!["data"]!["waiting"]!.array![0]; check("a program without a known signer", u["from"]?["known"] == false); expect("block", p.cmd("door.block", ["id": u["id"]!]), "done"); m.quit()
}
if let d = recordings { try! (everything.joined(separator: "\n") + "\n").write(to: d.appendingPathComponent("everything.jsonl"), atomically: true, encoding: .utf8) }
print("\n\(passed) right, \(failures) wrong"); exit(failures == 0 ? 0 : 1)
