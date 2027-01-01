#!/usr/bin/env python3
"""Draws the proposals in docs/drawings with the kit's colors and fonts. Needs Google Chrome. Run: python3 docs/drawings/source/make.py"""
import json, pathlib, subprocess, sys, tempfile, time
here = pathlib.Path(__file__).resolve(); root = here.parents[3]; out = here.parents[1]
colors = json.load(open(root / "remote-kit/style/tokens.json"))["colors"]
fonts = (root / "remote-kit/brand/fonts").as_uri()
ICON = {
    "radio": '<path d="M4.9 19.1C1 15.2 1 8.8 4.9 4.9M7.8 16.2c-2.3-2.3-2.3-6.1 0-8.5M16.2 7.8c2.3 2.3 2.3 6.1 0 8.5M19.1 4.9C23 8.8 23 15.1 19.1 19"/><circle cx="12" cy="12" r="2"/>',
    "sliders": '<path d="M21 4h-7M10 4H3M21 12h-9M8 12H3M21 20h-5M12 20H3M14 2v4M8 10v4M16 18v4"/>',
    "list": '<path d="M21 15V6M12 12H3M16 6H3M12 18H3"/><circle cx="18.5" cy="15.5" r="2.5"/>',
    "spark": '<path d="M9.9 15.5A2 2 0 0 0 8.5 14l-6-1.6a.5.5 0 0 1 0-1l6-1.5A2 2 0 0 0 9.9 8.500l1.600-6a.5.5 0 0 1 1 0L14 8.500A2 2 0 0 0 15.500 9.900l6 1.600a.5.5 0 0 1 0 1L15.500 14a2 2 0 0 0-1.400 1.400l-1.600 6a.5.5 0 0 1-1 0z"/>',
    "msg": '<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>',
    "wifi": '<path d="M12 20h.01M2 8.800a15 15 0 0 1 20 0M5 12.900a10 10 0 0 1 14 0M8.500 16.400a5 5 0 0 1 7 0"/>',
    "mac": '<rect width="20" height="14" x="2" y="3" rx="2"/><path d="M8 21h8M12 17v4"/>',
    "pause": '<rect x="14" y="4" width="4" height="16" rx="1"/><rect x="6" y="4" width="4" height="16" rx="1"/>',
    "stop": '<rect width="18" height="18" x="3" y="3" rx="2"/>',
    "updown": '<path d="m7 15 5 5 5-5M7 9l5-5 5 5"/>',
    "prev": '<path d="M19 20 9 12l10-8zM5 19V5"/>', "next": '<path d="m5 4 10 8-10 8zM19 5v14"/>',
    "load": '<path d="M21 12a9 9 0 1 1-6.200-8.600"/>',
}
def icon(n, s=18): return f'<svg width={s} height={s} viewBox="0 0 24 24" fill=none stroke=currentColor stroke-width=1.800 stroke-linecap=round stroke-linejoin=round>{ICON[n]}</svg>'
CSS = """
@font-face{font-family:I;src:url(FONTS/Inter-Regular.ttf);font-weight:400}@font-face{font-family:I;src:url(FONTS/Inter-SemiBold.ttf);font-weight:600}
@font-face{font-family:J;src:url(FONTS/JetBrainsMono-Regular.ttf)}
*{box-sizing:border-box;margin:0}body{background:var(--ground);color:var(--text);font:17px/22px I;padding:36px;width:max-content}
.sheet{display:flex;gap:44px;align-items:flex-start}.cap{font-weight:600;margin:0 0 10px 4px}.note{color:var(--textMuted);font-size:15px;line-height:21px;max-width:380px;margin:12px 4px 0}
.dev{background:var(--panel);border:10px solid #000;border-radius:34px;position:relative;overflow:hidden;outline:1px solid var(--border);display:flex;flex-direction:column}
.phone{width:413px;height:872px;border-radius:58px}.st{display:flex;justify-content:space-between;font-size:14px;font-weight:600;padding:10px 22px 0}.phone .st{padding:20px 44px 6px}
header{display:flex;align-items:center;justify-content:space-between;padding:12px 22px;border-bottom:1px solid var(--line);position:relative}header.live{border-bottom:3px solid var(--live)}
.t{font-weight:600;font-size:20px}.m{color:var(--textMuted)}.s{font-size:15px}.v{font:16px J}.row{display:flex;align-items:center;justify-content:space-between;min-height:44px;gap:10px}.row+.row,.ctl+.row,.row+.ctl,.ctl+.ctl{border-top:1px solid var(--line)}
.card{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:10px 16px 14px}.card h3{font-size:17px;padding:4px 0 8px}
.g{display:flex;gap:8px;align-items:center}.dot{width:9px;height:9px;border-radius:9px;background:var(--success)}.on{background:var(--live);color:#fff;border-radius:4px;padding:2px 8px;font-size:14px;font-weight:600}
.b{background:var(--raised);border:1px solid var(--border);border-radius:8px;min-height:44px;display:flex;align-items:center;justify-content:center;gap:8px;padding:0 14px}.hold{min-height:54px}.p{background:var(--primary);border:0;color:#fff;font-weight:600}.d{background:var(--danger);border:0;color:#fff;font-weight:600}
.off{opacity:.42}.two{display:grid;grid-template-columns:1fr 1fr;gap:10px}.stack{display:flex;flex-direction:column;gap:12px}.stack>.b{width:100%}
.ctl{padding:10px 0 14px}.tr{height:6px;border-radius:3px;background:var(--track);margin-top:16px;position:relative}.tr i{position:absolute;left:0;top:0;bottom:0;border-radius:3px;background:var(--accent)}.tr b{position:absolute;top:-9px;width:14px;height:24px;border-radius:4px;background:var(--accent);margin-left:-7px}
.me{flex:1;height:7px;border-radius:2px;background:var(--track);position:relative}.me i{position:absolute;inset:0 auto 0 0;background:var(--success);border-radius:2px}.me b{position:absolute;top:0;bottom:0;width:2px;background:var(--text)}
.sw{width:56px;height:30px;border-radius:15px;background:var(--primary);position:relative}.sw:after{content:"";position:absolute;right:3px;top:3px;width:34px;height:24px;border-radius:12px;background:#fff}
.fig{font-size:26px;font-weight:600;line-height:32px}.tile{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:10px 14px}.good{color:var(--success)}.w{color:var(--warning)}
.seg{display:flex;background:var(--dialogCard);border:1px solid var(--line);border-radius:24px;padding:4px}.seg span{padding:9px 16px;border-radius:20px}.seg .pk{background:var(--picked);color:var(--onPicked);font-weight:600}
.bar{display:flex;align-items:center;gap:20px;background:var(--dialogCard);border:1px solid var(--line);border-radius:28px;height:52px;padding:0 20px}.bar .tr{flex:1;margin:0}.bar .tr b{width:8px;height:18px;top:-6px;margin-left:-4px;border-radius:2px}
.tabs{display:flex;background:var(--dialogCard);border:1px solid var(--line);border-radius:32px;padding:4px;font-size:11.500px;line-height:14px;color:var(--textMuted);margin-top:8px}.tabs div{flex:1;display:flex;flex-direction:column;align-items:center;gap:4px;padding:8px 0;border-radius:28px;white-space:nowrap}.tabs .pk{background:var(--picked);color:var(--onPicked);font-weight:600}
.foot{position:absolute;left:14px;right:14px;bottom:20px}.body{padding:14px;flex:1;min-height:0}.cols{display:grid;gap:14px;align-items:start;padding:14px 20px}.fade{position:absolute;left:0;right:0;bottom:0;height:170px;background:linear-gradient(transparent,var(--panel) 45%)}.dim .bar>*{opacity:.42}.dev header{background:var(--panel);z-index:1}.hold{text-align:center}.notice{border:1px solid var(--border);border-radius:8px;padding:10px 14px;display:flex;gap:12px;align-items:center;background:var(--card)}
"""
def slider(n, v, f, held=""):
    return f'<div class=ctl><div class="{"off" if held else ""}"><div class=g style="justify-content:space-between"><span>{n}</span><span class=v>{v}</span></div><div class=tr><i style="width:{f}%"></i><b style="left:{f}%"></b></div></div>' + (f'<div class="g m s" style="margin-top:14px">{icon("mac",16)}{held}</div>' if held else "") + "</div>"
def controls(head=True, held=""):
    return ('<div class=card>' + ('<h3>Controls</h3>' if head else '') + slider("Glow", "0.62", 62) + slider("Fog", "0.30", 30, held) + slider("Camera speed", "1.00", 50)
        + f'<div class=row><span>Look</span><span class=g>Harbor {icon("updown")}</span></div><div class=row><span>Rain</span><span class=sw></span></div><div class=two style="margin-top:8px"><div class="b hold">Flash</div><div class="b hold">Next look</div></div></div>')
def now(): return ('<div class=card><h3>Now</h3><div class=row><span>Scene</span><span class=m>Harbor</span></div><div class=row><span>Tempo</span><span class="v m">118.0</span></div>'
    + "".join(f'<div class=row><span class=m style="width:48px">{n}</span><div class=me><i style="width:{a}%"></i><b style="left:{b}%"></b></div></div>' for n, a, b in (("Left", 62, 78), ("Right", 57, 74))) + "</div>")
def tiles(cols): return f'<div style="display:grid;gap:10px;grid-template-columns:repeat({cols},1fr)">' + "".join(f'<div class=tile><div class="fig {c}">{a}</div><div class="m s">{b}</div></div>' for a, b, c in (("63 fps", "15.8 ms a frame", ""), ("6.2 ms", "GPU", ""), ("0", "dropped", "good"), ("99%", "even", "good"))) + "</div>"
def show(live): 
    return (f'<div class="card stack"><div><h3 style="padding-bottom:10px">Show</h3><div class=row style="border-top:1px solid var(--line)"><span class=g>{icon("mac")}Projection</span><span class=m>{"Studio Display" if live else "Off"}</span></div></div>'
        + (f'<div class="b hold">Hold to stop projection</div><div class="b hold d">Hold to stop show</div>' if live else f'<div class="b hold">Hold to start projection</div><div class="b p">Start show…</div>') + '</div>')
def setlist(live):
    rows = [("Night Harbor", '<span class=m>Showing</span>' if live else '<span class=m>Open</span>'), ("Glass Garden", f'<span class="m g">{icon("load")}Loading</span>' if live else '<div class=b>Cue</div>'), ("Tidal", '<span class="w s">File not found</span>')] + [(n, f'<div class="b {"off" if live else ""}">Cue</div>') for n in ("Paper Birds", "Last Train")]
    return ('<div class=card><h3>Set list</h3>' + "".join(f'<div class=row style="min-height:54px"><span class=g><span class="v m">{i}</span>{n}</span>{x}</div>' for i, (n, x) in enumerate(rows, 1))
        + f'<div class=two style="margin-top:6px"><div class="b off">{icon("prev")}Previous</div><div class="b {"off" if live else ""}">{icon("next")}Next</div></div></div>')
def bar(): return f'<div class=bar>{icon("pause",22)}{icon("stop",22)}<div class=tr><i style="width:33%"></i><b style="left:33%"></b></div><span class=v>01:23 <span class=m>/ 04:12</span></span></div>'
def ipad(w, h, live, cap):
    left = 330 if w < 900 else 380
    name = '<span class=t>Night Harbor</span>' + ('<span class=on>SHOW ON</span><span class="v m">0:42:10</span>' if live else '<span class=m>Studio Mac</span>')
    if w < 900: name = f'<div><div class=t>Night Harbor</div><div class=g style="margin-top:2px">' + ('<span class=on>SHOW ON</span><span class="v m">0:42:10</span>' if live else '<span class="m s">Studio Mac</span>') + '</div></div>'
    return (f'<div><p class=cap>{cap}</p><div class=dev style="width:{w+20}px;height:{h+20}px"><div class=st><span>21:47</span>{icon("wifi",15)}</div><header class="{"live" if live else ""}"><div class=g>{name}</div><div class=seg><span class=pk>Perform</span><span class=m>Orchestrator</span><span class=m>Messages</span></div><div class="g m s"><span class=dot></span>{icon("wifi")}Wi-Fi</div></header>'
        f'<div class=cols style="grid-template-columns:{left}px 1fr"><div class=stack>{show(live)}{setlist(live)}</div><div class=stack>{controls(True, "Held at the Mac" if live else "")}{now()}{tiles(4 if w > 900 else 2)}</div></div><div class=foot style="left:20px;right:20px">{bar()}</div></div></div>')
def grid(title, names, top=False): return f'<div class=card style="margin-top:12px"><h3>{title}</h3><div class=two>' + "".join(f'<div class="b hold">{n}</div>' for n in names) + "</div></div>"
def phone(body, cap, note, dim=False):
    tabs = "".join(f'<div class="{"pk" if n == "Controls" else ""}">{icon(i,20)}{n}</div>' for i, n in (("radio", "Show"), ("sliders", "Controls"), ("list", "Set list"), ("spark", "Orchestrator"), ("msg", "Messages")))
    return (f'<div><p class=cap>{cap}</p><div class="dev phone"><div class=st><span>21:47</span>{icon("wifi",15)}</div><header><div><div class=t>Night Harbor</div><div class="m s">Studio Mac</div></div><div class="g m s"><span class=dot></span>{icon("wifi")}Wi-Fi</div></header><div class=body style="overflow:hidden">{body}</div><div class=fade></div><div class=foot><div class="{"dim" if dim else ""}">{bar()}</div><div class=tabs>{tabs}</div></div></div><p class=note>{note}</p></div>')
few = grid("States", ["Calm", "Storm"]) + grid("Presets", ["Soft", "Hard light"])
many = grid("States", ["Calm", "Storm", "First light", "Low tide", "Fog rolls in from the sea", "Blackout"]) + grid("Presets", ["Soft", "Hard light", "Deep blue"])
def scrolled(by, body): return f'<div style="margin-top:-{by}px">{body}</div>'
pages = {
    "k8-ipad-two-columns": '<div class=sheet>' + ipad(834, 1194, False, "iPad 11-inch, portrait: no show") + ipad(834, 1194, True, "iPad 11-inch, portrait: the show is on") + '</div><div style="height:36px"></div><div class=sheet>' + ipad(1032, 1194, True, "iPad 13-inch, portrait (top part)") + '</div>',
    "k6-states-and-presets": '<div class=sheet>' + phone(controls(False) + few, "The page as it opens", "Controls stay first, as approved. States and presets are two cards below them.")
        + phone(scrolled(310, controls(False) + few), "Scrolled down", "One tap goes there. A project without states or presets has no card for them. Nothing is marked as chosen: the Mac doesn't say which one is.")
        + phone(f'<div class=notice>{icon("spark",22)}<span>An agent is working. Controls are back when it finishes.</span></div><div style="height:12px"></div>' + f'<div class=off>{scrolled(0, controls(False) + few)}</div>', "While an agent works", "Grayed like the controls, also while a take plays, a project loads or the connection is lost.", True)
        + phone(scrolled(455, controls(False) + many), "A project with many", "The cards grow and the page scrolls. A long name takes two lines.") + '</div>',
}
def finished(path):
    """A PNG is whole when its last chunk is there."""
    return path.exists() and path.read_bytes()[-8:-4] == b"IEND"

with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) if sys.version_info >= (3, 10) else tempfile.TemporaryDirectory() as tmp:
    jobs = []
    for name, body in pages.items():
        for mode in ("dark", "light"):
            w, h = (1900, 2640) if name.startswith("k8") else (1900, 1080)
            vars_ = "".join(f"--{k}:{v[mode]};" for k, v in colors.items())
            f = pathlib.Path(tmp) / f"{name}-{mode}.html"
            f.write_text(f"<!doctype html><meta charset=utf-8><style>:root{{{vars_}}}{CSS.replace('FONTS', fonts)}</style>{body}")
            png = out / f"{f.stem}.png"
            png.unlink(missing_ok=True)
            # Chrome may stay open after the picture is written, so it is stopped then.
            jobs.append((png, subprocess.Popen(["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "--headless=new", f"--user-data-dir={tmp}/{f.stem}", "--no-first-run",
                "--disable-background-networking", "--disable-component-update", "--hide-scrollbars", "--allow-file-access-from-files", "--force-device-scale-factor=1.5",
                f"--window-size={w},{h}", f"--screenshot={png}", f.as_uri()], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)))
    end = time.time() + 40
    while time.time() < end and not all(finished(png) for png, _ in jobs):
        time.sleep(0.2)
    for _, chrome in jobs:
        chrome.terminate()
        chrome.wait(10)
    time.sleep(0.5)
    missing = [png.name for png, _ in jobs if not finished(png)]
    if missing: sys.exit(f"Not drawn: {missing}")
