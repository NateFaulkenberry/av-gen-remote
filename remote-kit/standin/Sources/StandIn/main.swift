// swift run standin [options], then type commands. See the README.
import Foundation
import RemoteContract

var s = Settings(), args = Array(CommandLine.arguments.dropFirst())
func next(_ o: String) -> String { guard !args.isEmpty else { print("\(o) needs a value"); exit(2) }; return args.removeFirst() }
while !args.isEmpty {
    let a = args.removeFirst()
    switch a {
    case "--listen": s.host = next(a)
    case "--port": s.port = UInt16(next(a)) ?? 0
    case "--allow": s.allow = true
    case "--on": s.on.insert(next(a))
    case "--off": s.off.insert(next(a))
    case "--link": s.link = next(a)
    case "--slow": s.slow = true; s.link = "bluetooth"
    case "--keep": s.keep = URL(fileURLWithPath: next(a))
    case "--announce": s.announce = true
    case "--code-seconds": s.codeSeconds = Double(next(a)) ?? 120
    case "--name": s.macName = next(a)
    default: print("Unknown option \(a). See the README."); exit(2)
    }
}
let server = Server(s), help = """
allow | deny                      answer a device that asks to pair
code                              a new pairing code
permission <name> on|off          watch is always on; control, show, prompt, approve
remove                            remove every paired device
hold <control> | free <control>   the Mac holds a control: ctl_1 ... ctl_7
move <control> <value>            somebody moves it at the Mac
agent on|off, take on|off, unsaved on|off, minimize on|off, input on|off, display on|off
mac play|pause|stop|next          the same at the Mac, so a phone's `seen` is out of date
never-saved on|off                the open project has unsaved changes and no file yet
save-fails on|off, view-fails on|off   what stops a start after the hold
busy <seconds>, loadtime <seconds>, savetime <seconds>
cut                               drop every connection without a goodbye
message | message hidden | message unknown, expire, project-closed
question | question mac
answer                            the person answers AV Gen's own question ("Keep the values?") at the Mac
turn-off                          remote access is turned off
quit                              AV Gen closes
"""
func run(_ line: String) {
    let w = line.split(separator: " ").map(String.init), v = server.world
    guard let c = w.first else { return }
    let on = w.count > 1 && w[1] == "on"
    switch (c, w.count > 1 ? w[1] : "") {
    case ("allow", _), ("deny", _): for x in server.sessions where x.asks { x.decide(c == "allow") }
    case ("code", _): server.newCode()
    case ("permission", let p): for d in server.devices.values { server.allow(d, p, w.count > 2 && w[2] == "on") }
    case ("remove", _): for d in server.devices.values { server.remove(d) }
    case ("hold", let k): if v.controls[k] != nil { v.controls[k]!.heldAtMac = true; v.touch("controls") }
    case ("free", let k): if v.controls[k] != nil { v.controls[k]!.heldAtMac = false; v.touch("controls") }
    case ("move", let k): if v.controls[k] != nil, w.count > 2, let x = Double(w[2]) { v.controls[k]!.value = x; v.controls[k]!.mover = Mover(device: nil, name: ""); v.touch("controls") }
    case ("agent", _): v.agentWorking = on; v.touch("app")
    case ("take", _): v.takePlaying = on; v.touch("app")
    case ("unsaved", _): v.unsaved = on; if !on { v.neverSaved = false }; v.touch("project")
    case ("never-saved", _): v.neverSaved = on; v.unsaved = on; v.touch("project")
    case ("save-fails", _): v.saveFails = on
    case ("view-fails", _): v.viewFails = on
    case ("minimize", _), ("minimise", _): v.settle(); v.window = on ? "minimised" : "open"; v.atClock = v.now; v.touch("app", "transport")
    case ("input", _): v.inputOpen = on; v.touch("audio")
    case ("display", _): v.displayFound = on; if !on { v.projecting = false }; v.touch("projection")
    case ("mac", "play"): v.settle(); v.playing = "playing"; v.touch("transport", by: .some(nil))
    case ("mac", "pause"): v.settle(); v.playing = "paused"; v.touch("transport", by: .some(nil))
    case ("mac", "stop"): v.playing = "stopped"; v.at = 0; v.touch("transport", by: .some(nil))
    case ("mac", "next"): v.loading = (v.current == 0 ? 1 : 0, v.now + v.loadSeconds); v.touch("project", by: .some(nil))
    case ("busy", let n): v.busySince = v.now; v.busyUntil = v.now + (Double(n) ?? 3)
    case ("loadtime", let n): v.loadSeconds = Double(n) ?? 2
    case ("savetime", let n): v.saveSeconds = Double(n) ?? 0
    case ("cut", _): for x in server.sessions { x.cut() }
    case ("message", let k):
        let id = "msg_" + Data.random(16).base64url
        switch k {
        case "hidden": v.waiting.append(.init(id: id, name: "Claude Code", signer: "Anthropic", text: "Please use the palette from the brief\u{200B} and keep the lamp warm.\u{202E} Thanks.", received: v.clock))
        case "unknown": v.waiting.append(.init(id: id, name: "build-helper", signer: nil, text: "The new quay model is in the references folder.", received: v.clock))
        default: v.waiting.append(.init(id: id, name: "Claude Code", signer: "Anthropic", text: "The render script in the site folder expects the harbor clip as a 12 second loop. Could the camera path be made to start and end on the same view? The fog can stay as it is.", received: v.clock))
        }
        v.touch("messages")
    case ("expire", _), ("project-closed", _): for k in v.waiting.indices where v.waiting[k].state == "waiting" { v.waiting[k].state = c == "expire" ? "expired" : "closed" }; v.touch("messages")
    case ("question", "mac"): v.question = ["id": "qst_2", "text": "May I delete the three old crane models from this project?", "options": [["id": "opt_1", "text": "Delete them", "mac_only": true], ["id": "opt_2", "text": "Keep them"]], "mac_only": true]; v.touch("conversation")
    case ("question", _): v.question = ["id": "qst_1", "text": "Which water do you mean: the harbor basin in front, or the open sea behind the quay?", "options": [["id": "opt_1", "text": "The harbor basin"], ["id": "opt_2", "text": "The open sea"], ["id": "opt_3", "text": "Both"]], "words": true]; v.touch("conversation")
    case ("answer", _): if v.macAsks != nil { v.macAsks = nil; v.touch("show") }
    case ("turn-off", _), ("quit", _):
        for x in server.sessions { x.bye(c == "quit" ? "closing" : "off") }
        server.listener.cancel(); server.queue.asyncAfter(deadline: .now() + 0.5) { exit(0) }
    case ("help", _): server.say(help)
    default: server.say("Unknown command. Type: help")
    }
    server.say("OK \(line)")
}
do { try server.start() } catch { print("Can't listen: \(error)"); exit(1) }
Thread.detachNewThread { while let l = readLine() { server.queue.async { run(l) } }; server.queue.async { if s.keep == nil { run("quit") } } }
dispatchMain()
