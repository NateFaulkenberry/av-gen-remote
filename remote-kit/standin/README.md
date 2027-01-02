# The stand-in

A small Mac program that behaves as AV Gen on the Mac should, with five made-up projects. Needs Xcode, nothing else. macOS 14 or later.

```
swift run standin               prints a pairing code; type "allow" when a device asks
swift run testclient            starts stand-ins of its own and checks the whole contract; about 1 minute
swift run make-vectors --check ../vectors
```

It listens on 127.0.0.1 only, which is enough for the iOS simulator. For a real phone: `--listen <this Mac's address> --announce`. **That opens it to your network**, and was not tried. Keys are in memory and gone when it stops; it never touches the Keychain. `--keep <file>` keeps a TEST identity and the paired devices in a plain file.

| Option | |
|---|---|
| `--allow` | allow every device without asking |
| `--on <permission>`, `--off <permission>` | what a new device gets: control, show, prompt, approve |
| `--port <n>` | else any free port |
| `--link <wifi, cable, bluetooth, vpn>` | what `link` says. It doesn't change the connection |
| `--slow` | about 200 kbit/s and 60 ms, and says bluetooth |
| `--code-seconds <n>` | how long a code is good |
| `--name <name>` | the Mac's name |
| `--keep <file>` | keep identity and devices between runs |
| `--listen <address>`, `--announce` | see above |

While it runs, type:

```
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
```

`Sources/RemoteContract` is a library for macOS and iOS: bytes, pairing code, joining state, hidden characters, and the connection. Use it in the app or write your own; the vectors decide.

Not like the real AV Gen on the Mac: nothing is drawn, levels and frame times are made up, loading takes a fixed time, and the orchestrator answers with one sentence.
