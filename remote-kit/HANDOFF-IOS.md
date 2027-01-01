Written for: the agent that builds AV Gen for iPhone and iPad, in its own repository.

# AV Gen for iPhone and iPad: hand-off, edition 5

AV Gen is a Mac app that draws pictures to music, live on a display or as a video. This kit describes its iPhone and iPad app, which controls it from across the room. **Both are called "AV Gen".** Where that could confuse, this kit writes "AV Gen on the Mac" and "the iPhone and iPad app"; "the app" alone is always the one you build. You need nothing else: no AV Gen code, no account, no cloud service.

## 0. Read this first

**The Mac's side of this connection does not exist yet.** This kit is the contract that both sides will be built to. What runs today is the stand-in in this kit, a small Mac program that behaves as AV Gen on the Mac should.

| Word in this kit | Meaning |
|---|---|
| **settled** | Decided. Build on it. Only its detail could change, in a new edition |
| **proposed** | Our best choice, tried against the stand-in only. It may change when the Mac's side is built |
| **planned** | Comes after the first version. The stand-in has it, so you can try it, but build it last |

The screens, the app icon and the app's name are settled: the owner of AV Gen approved them on 1 January 2027.

**Not possible to test until the Mac's side exists:** a real show, real projects, real timing and load, and anything between the app and the real AV Gen on the Mac. Section 13 has the whole list.

**Editions.** This is edition 5 of the kit. It describes protocol version 1, draft 5. Every change to the kit gets a new edition number and an entry in `CHANGES.md`, under Added, Changed, Removed or Clarified. The draft number moves only when the protocol itself changes, and then it becomes that edition's number. So it is 5 now: edition 5 changed the start of a show (7.5). Editions 2 to 4 changed words, screens and a fault in `Link`, and their draft was 1. Words that people read have American spelling; names in the protocol stay as they are, also `minimised`. The Mac sends its draft number as `draft` in `hello`; when the contract is final, `draft` goes away. If `draft` is there and isn't 5, log it and go on. If you find something wrong or missing, write it down with the section number and send it back; don't work around it silently.

**In the kit.** The files below come in `remote-kit.zip`, handed over together with this page. If you only have the page, ask for the zip before you start.

| | |
|---|---|
| `HANDOFF-IOS.md`, `index.html` | this text; the page has the pictures in it too |
| `CONTRACT-CHOICES.md` | each byte format and rule that this edition chose, and why |
| `CHANGES.md` | what changed in each edition |
| `schema/remote-v1.schema.json` | every message, for a validator |
| `vectors/` | right and wrong examples of every calculation. **Test keys only** |
| `recordings/` | whole conversations between the test client and the stand-in |
| `standin/` | the stand-in, a test client, and `RemoteContract`, a Swift library you may use as it is |
| `style/` | colors and type as Swift files, and `STYLE.md` |
| `brand/` | logo, icon layers, fonts, and how they may be used |
| `screens/` | the approved screens, dark and light |

**Start here:** `cd standin && swift run standin`, then in a second window `swift run testclient`.

## 1. What the app is for

One person stands in a hall, away from the Mac. On the phone they see what AV Gen on the Mac is doing, move the project's controls, change project, and start and stop the show. Later they also write to AV Gen's orchestrator (its built-in assistant) and approve messages that other programs want to send to it.

**There is no live picture of the show in the app, and none is planned.** The app shows a read-out: show state, scene, position, levels, performance. The only pictures are small results in the orchestrator's conversation, sent when asked for (planned).

### The five permissions (settled)

The Mac gives each device its own permissions. The app can't change them; it can only show them.

| Permission | At the Mac it is called | What it allows | After pairing |
|---|---|---|---|
| `watch` | Watch | See the read-out. Always on for a paired device. | on |
| `control` | Control | Play, pause, stop, move in the song; the project's controls, states and presets; the set list. | on |
| `show` | Start and stop the show | Start and stop the show and the projection. | off |
| `prompt` | Write to the orchestrator | Read the conversation, write, answer questions. Turns itself off 8 hours after it was turned on. | off |
| `approve` | Approve messages | See messages from other programs; approve, decline, block. | off |

Right after pairing a device has Watch and Control. A permission can change at any moment, also during a show. Part `access` has the truth; `welcome.can` has it at login. Nothing else decides what the app offers. A command without its permission is refused with `not_allowed`.

There is no lock that stops all devices, and no "always allow" for messages. Don't draw either.

## 2. Screens and states

**The screens are approved (1 January 2027).** Build them as drawn, from `screens/`, dark and light. If something in them can't be built or doesn't work on a real phone, ask; don't redesign it. Where a case isn't drawn, 2.1 to 2.6 say in words what to build. **Where a picture and the text differ, the picture in `screens/` wins**, except for the projection row (2.1).

**The app is called "AV Gen"**, the same as the Mac app, under its icon and wherever it names itself (the owner, 1 January 2027). In its own words on the screen, name the Mac whenever you mean the other side: "Studio Mac is busy", "Turn on at the Mac". The names inside the protocol keep "remote": `_avgen-remote._tcp`, `avgen.remote.v1`, `avgen-remote:` and the signed texts. Nobody sees them; don't change them.

| Screen | Needs | States it must have |
|---|---|---|
| Macs and pairing | — | no Mac yet; the device's name; scanning; waiting for Allow at the Mac; code expired; another Mac answers; not allowed at the Mac; the other failures (2.3); the list of Macs |
| Show (read-out) | `watch` | connected by Wi-Fi, cable, Bluetooth or VPN; reconnecting, with old values grayed; the Mac is busy; AV Gen minimized; AV Gen closed; this device removed |
| Show (start and stop) | `show` | no show, with the projection row (2.1); what is ready and what is not; hold to start; saving (7.5); running; hold to stop; a question at the Mac (2.5); permission off |
| Controls | `control` | free; held at the Mac; another device is moving it; an agent is working; a take is playing; no controls in this project; permission off |
| Set list | `control` | the open project; loading; unsaved changes, with Save and switch; refused during a show; a file that is missing |
| Orchestrator (planned) | `prompt` | permission off; locked until Face ID; open, with the time left; working; a question; a question that only the Mac can answer |
| Messages (planned) | `approve` | permission off; none waiting; one or more waiting, whole text, hidden characters marked; expired or withdrawn |

- Five tabs on the phone: Show, Controls, Set list, Orchestrator, Messages. On a wide iPad window, controls and set list stand side by side and the show's state is always in view (2.6).
- A permission that is off: the tab stays, and its page says which one is off and where to turn it on, as drawn: **"Control" is off**, and under it "Turn it on for this iPhone at the Mac, in Settings, Remote access." On the Show page the same words stand in the Show card, in place of the buttons, and the read-out stays. On an iPad say "this iPad". Never an empty page.
- **The Messages tab shows a dot when something waits, never a number**, on phone and iPad. The dot doesn't change the tab's width. Inside the page "1 of 3" is fine.
- The transport (play or pause, stop, position) stays above the tabs on Show, Controls and Set list.
- The connection's name and a colored dot are always in view.
- Keep the screen awake while a show runs and the app is open.

### 2.1 The projection, also without a show

The projection can be on with no show running, for example after a show was stopped. So the Show card always has the projection row and its hold button while this device has `show`:

| | Row | Button |
|---|---|---|
| no show | Projection: the display's name, or "Off" | "Hold to start projection" or "Hold to stop projection", **above "Start show…"** |
| a show is running | as drawn | as drawn, above "Hold to stop show" |

- Hold 1 second to start, 2 seconds to stop. Use the parts of the screen "The show is on, no projection".
- Grayed while it can't be used: the connection is lost or the Mac is busy; for starting also while a project loads or when `projection.found` is false. Then the row says "Studio Display not found".
- `show` is off: the row stays, without buttons, as drawn.

### 2.2 The name of this device

iOS gives an app only "iPhone" or "iPad", not the name the person chose. Don't ask Apple for the entitlement that gives it. Ask the person instead, once, **before the camera opens or a code is pasted**, so that the code's 2 minutes don't run while they type:

- Title "Name this iPhone" (or iPad), one text field, one button, "Continue". The field already has "iPhone" or "iPad", so one tap is enough. One line under it: "The Mac shows this name."
- **The protocol allows 1 to 64 characters, counted as Unicode scalars, of any kind** (an "é" may be one or two, an emoji up to ten). The Mac closes with `bad_message` if it is empty or longer. Two devices may have the same name.
- The app takes spaces and line ends off both ends, takes out line ends and control characters, stops at 64, and uses "iPhone" or "iPad" if nothing is left. Sign exactly the text that is sent.
- Keep the name and fill it in for the next Mac. It can't be changed for a Mac that is paired; pair again for that.

### 2.3 Every failure, its words and its button

The layout is that of the drawn failure screens: mark, one sentence, one button. "Studio Mac" stands for the Mac's name; on an iPad say "this iPad". The marks are in `style/STYLE.md`.

| Case | When | Mark | Sentence | Button |
|---|---|---|---|---|
| The code has expired (drawn) | `code_over`, `bad_proof` | clock | This code has expired | Scan a new code |
| Another Mac answers (drawn) | the fingerprint differs | warning | This is not the Mac from the code. Under it: Nothing was sent to it. | Scan again |
| Not allowed (drawn) | `not_allowed` | bad | Studio Mac didn't allow this iPhone | Scan again |
| Removed (drawn) | `removed`, `unknown_device` | not allowed | This iPhone was removed at the Mac | Scan a new code; Other Macs |
| AV Gen closed (drawn) | `closing` | unplugged | AV Gen was closed on the Mac | Connect; Other Macs |
| Nobody answered | `no_answer` | clock | Nobody chose Allow on Studio Mac | Scan a new code |
| The Mac is full | `devices_full` | warning | Studio Mac has 8 devices already, so one must be removed there first | Scan a new code |
| Too many connected | `too_many_connected` | warning | Four devices are connected to Studio Mac already | Try again |
| Too many tries | `too_many_tries` | clock | Too many tries, so wait 12 seconds | Try again, grayed until `retry_ms` is over; the seconds count down |
| Turned off | `off` | unplugged | Remote access was turned off on Studio Mac | Connect |
| The app is too old | 4.4, step 2 | warning | Update AV Gen on this iPhone | Open App Store |
| The Mac is too old | 4.4, step 2 | warning | Update AV Gen on Studio Mac | Try again |
| Login not accepted | `bad_signature` | bad | Studio Mac didn't accept this iPhone | Scan a new code |
| Local Network refused | 3, "The Local Network question" | not allowed | AV Gen may not use the local network | Open Settings |
| Camera refused | the camera permission is denied or restricted | not allowed | AV Gen may not use the camera | Open Settings. **"Paste the code" stays** under it |
| The Mac can't be reached while pairing | no address answers | warning | Studio Mac doesn't answer | Try again |
| Not our code | 4.3: not `avgen-remote:`, or a fault in it | warning | This is not a code from AV Gen | Scan again |
| A code of another version | 4.3 | warning | Update AV Gen on this iPhone | Open App Store |
| A fault | `bad_message`, `too_big` | warning | Something went wrong in AV Gen on this iPhone | Try again |

- "Open Settings" opens the app's own page (`UIApplication.openSettingsURLString`). When the app is active again, look again and go on by itself if the permission is there now.
- "Open App Store" can't work before the app is in the App Store. Until then leave the button out.
- "Scan a new code" and "Scan again" open the camera; "Paste the code" is there too.
- `too_slow`, `link_slow` and `quiet` have no screen: connect again and show "Reconnecting". `replaced` shows nothing when the app made the new connection itself.

### 2.4 The list of Macs, and forgetting one

- Tapping the Mac's name in the header opens the list. Give it a 44-point target and the VoiceOver name "Studio Mac, show all Macs". The connection stays until another Mac is chosen.
- During a show the header has the show's time where the name was, as drawn, so there is no way to the list then.
- Swipe a Mac to forget it. Then ask. Title: "Forget Studio Mac?" Text: "This iPhone must also be removed at the Mac, in Settings, Remote access." Buttons: **Forget**, in the system's color for deleting, and Cancel.
- Forget closes the connection and deletes the Mac, its two keys and the device id from this iPhone. There is no command that removes the device at the Mac; until somebody does, it counts as one of the 8.

### 2.5 A question that waits at the Mac

`show.mac_asks` has its words, for example "Keep the values?". Show the one-line notice at the top of the Show page (on a wide iPad window, where the show's state is): **"Keep the values? Answer at the Mac."** No button, and nothing to close it with.

Keep it until the field is gone from part `show`. The Mac takes it away with `null` when the person has answered, or when the question is over because a new show began; after a resume it is simply not there. At most one notice is on a screen: "Reconnecting" and "busy" go first, and this one comes back after them.

From `recordings/mac-asks.jsonl`:

```
app → {"args": {}, "id": "c15", "name": "show.stop", "t": "cmd"}
Mac → {"id": "c15", "seq": 17, "t": "done"}
Mac → {"parts": {"controls": {"ctl_1": {"by": {"who": "you"}, "held": {"who": "you"}, "value": 0.4}}, "show": {"mac_asks": "Keep the values?", "on": false, "since": null}, "transport": {"clock": 657}}, "seq": 18, "t": "state"}
Mac → {"parts": {"controls": {"ctl_1": {"held": null}}}, "seq": 19, "t": "state"}
Mac → {"parts": {"show": {"mac_asks": null}}, "seq": 21, "t": "state"}
```

### 2.6 Sizes and turning

- **iPhone: portrait only.**
- **iPad, by the width of the window, not the device:** three columns as drawn from 1,100 points; two columns from 700; below that the phone's layout.
- **Two columns are not drawn and not approved. Don't build them before the owner has said yes to pictures.** Until then use the phone's layout up to 1,100 points.

### 2.7 Scene states and presets

`scene_state.go` and `preset.recall` are part of the first version. Build and test the commands and read `project.states` and `project.presets`. **Show nothing of them** until a drawing is approved: no button, no list, no empty place.

## 3. Connections

Every connection carries the same TLS, login and messages. Wi-Fi, cable and VPN differ only in the address. The app tries the last place of each kind in this order: **cable, Wi-Fi, Bluetooth, VPN**. Always call the last one "VPN", never by a product's or an interface's name.

| | Stage | How | Frameworks |
|---|---|---|---|
| **Wi-Fi** | first | found by Bonjour, or by an address from the code | Network: `NWBrowser`, `NWConnection`, `NWProtocolWebSocket` |
| **Cable** | second | the same, over the USB cable's network. Whether iOS allows it is not known yet | the same |
| **Bluetooth** | planned | an L2CAP channel used as a plain pipe, with the same TLS inside | CoreBluetooth: `CBCentralManager`, `CBL2CAPChannel` |
| **VPN** | planned | by an address from the code, or typed in | as Wi-Fi |

**Bonjour (settled).** Type `_avgen-remote._tcp`. The instance's name and the text field `id` are the Mac's id: 11 characters, random, always the same for that Mac. `v=1`. The Mac announces no name of a person, a Mac or a project. Match the id with the Macs you have paired; show your stored name.

**The port** is never fixed in the app. Take it from the code or from Bonjour.

**Opening the connection (proved against the stand-in).** TLS 1.3 over TCP, then a WebSocket with the subprotocol `avgen.remote.v1`, path `/`.
- Give `NWConnection` a **URL endpoint**: `.url("wss://192.0.2.10:47117/")`. With `.hostPort` the WebSocket did not open in our runs.
- So a Bonjour result must become an address first. One way: open a plain TCP `NWConnection` to the result, read `currentPath?.remoteEndpoint`, close it. This step is not proved, because the tests here stay on one Mac.
- Put an IPv6 address in square brackets and write `%` as `%25`.
- `standin/Sources/RemoteContract/Link.swift` does all of this except Bonjour. You may use it as it is.

**The Local Network question.** iOS asks the person at the first connection. Apple's TN3179 says: the system "may deny the operation immediately, before the user has responded to the alert", and to use an API that waits. So:
- `.waiting` is not a failure. `Link` keeps waiting, up to 60 seconds for a first connection (`patience`), and tells the app with `onWaiting`. Only when the other side itself refuses, or TLS fails, does it end at once. For coming back to a known Mac give 5 seconds.
- Show "Connecting to Studio Mac" meanwhile, with Cancel. While the question is on the screen the app is not active. When it is active again, call `retry()`.
- If `onWaiting(true)` comes again, or `Link` is still waiting 2 seconds after `retry()`, show "AV Gen may not use the local network" (2.3). `Link` ends with `localNetworkDenied` if nobody does anything.
- The code is good for 2 minutes, so a person who answers quickly needs no new one.
- **The simulator never asks.** TN3179 says so. Only a real phone can prove this part; section 13 has the list. To be asked again, delete the app.

**Info.plist**

| Key | When | Text, for example |
|---|---|---|
| `CFBundleDisplayName` | first | AV Gen |
| `NSLocalNetworkUsageDescription` | first | AV Gen finds your Mac on this network and connects to it. |
| `NSBonjourServices` | first | one entry: `_avgen-remote._tcp` |
| `NSCameraUsageDescription` | first | AV Gen scans the code that your Mac shows. |
| `NSFaceIDUsageDescription` | at the writing stage | AV Gen checks that it's you before you write or approve. |
| `NSBluetoothAlwaysUsageDescription` | at the Bluetooth stage | AV Gen connects to your Mac when there is no network. |

Ask at the moment of use, never at the first start. If the person refuses Local Network, say so and link to Settings. Don't add an exception to App Transport Security: `NWConnection` doesn't need one.

**Bluetooth (planned, nothing tried).** The app finds the Mac's service, opens the L2CAP channel it names, and joins the channel to a local connection, so that `Link` runs unchanged. The service's id comes in a later edition. Expect about 200 kbit/s and 60 ms; `swift run standin --slow` behaves like that. On Bluetooth ask for state 5 times a second and meters twice.

## 4. Pairing and login

### 4.1 Rules for bytes (proposed)

- **Binary values in JSON** are base64url without padding (RFC 4648, section 5). Refuse padding and the other alphabet.
- **Public keys:** P-256, X9.63 uncompressed, 65 bytes that begin with `04`. In CryptoKit: `publicKey.x963Representation`.
- **Signatures:** ECDSA P-256 with SHA-256, in DER. In CryptoKit: `signature(for: bytes).derRepresentation`.
- **The Mac's fingerprint:** SHA-256 of the 91-byte DER SubjectPublicKeyInfo of its key. For P-256 that is the fixed 26 bytes `3059301306072a8648ce3d020106082a8648ce3d030107034200` and then the 65 bytes of the key.
- **The session value** is the TLS exporter (RFC 8446, section 7.5) with label `EXPORTER-avgen-remote`, no context, 32 bytes. In Network: `sec_protocol_metadata_create_secret`. It is different on every connection, so nothing that was signed can be used on another one.
- **Bytes that are signed** are a list of fields. Each field is its length as 4 bytes, most significant first, and then its bytes. Text goes in as UTF-8, exactly as it stands in the message.

```
joined(a, b, …) = len(a) ‖ a ‖ len(b) ‖ b ‖ …
```

| For | Made with | Fields, in order |
|---|---|---|
| `pair.proof` | HMAC-SHA256, key = the code's 16 secret bytes | `"avgen-remote/1 pair"`, fingerprint, session, nonce, login key, Face ID key (empty if there is none), name, kind |
| `login.sig` | the login key | `"avgen-remote/1 login"`, fingerprint, session, nonce, device id, `"1"` |
| `prompt.unlock` `sig` | the Face ID key | `"avgen-remote/1 unlock"`, fingerprint, session, challenge, device id |
| `door.approve` `sig` | the Face ID key | `"avgen-remote/1 approve"`, fingerprint, session, challenge, device id, message id, text hash |

Fingerprint, session, nonce, challenge and text hash go in as their 32 raw bytes, keys as their 65 raw bytes. Device and message ids go in as text, with their prefix. `Bytes.swift` has all of it; the vectors have the bytes in hex, so you can compare step by step.

### 4.2 The two keys on the phone (settled)

```swift
import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// The login key: made on this device, kept in the Secure Enclave, usable while the phone is unlocked.
func makeLoginKey() throws -> SecureEnclave.P256.Signing.PrivateKey {
    let a = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .privateKeyUsage, nil)!
    return try SecureEnclave.P256.Signing.PrivateKey(accessControl: a)
}
/// The Face ID key: every signature asks for Face ID, and it is gone when the faces on the phone change.
func makeFaceKey() throws -> SecureEnclave.P256.Signing.PrivateKey {
    let a = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet], nil)!
    return try SecureEnclave.P256.Signing.PrivateKey(accessControl: a)
}
/// What is kept in the Keychain (this device only) is key.dataRepresentation; only this phone's Enclave can use it.
func sign(_ bytes: Data, with kept: Data, reason: String) throws -> Data {
    let c = LAContext(); c.localizedReason = reason
    let k = try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: kept, authenticationContext: c)
    return try k.signature(for: bytes).derRepresentation
}
```

This code was checked by the compiler for iOS 17; it was not run, because the Secure Enclave and Face ID need a device. In the simulator use a software key instead, and never in a release build.

The Face ID key is made during pairing. Making it doesn't ask for Face ID; using it does. It stops working when the faces on the phone change. Then writing and approving are refused until the device is paired again; everything else goes on. A device without Face ID pairs without `face_key`.

Keep in the Keychain, this device only: both keys' `dataRepresentation`, the device id, the Mac's fingerprint, id, name, and the last places. **Never keep the code's secret.**

### 4.3 The pairing code (proposed)

```
avgen-remote:1?k=8TLUCp8gcdOPSff7MR-xVvzOT-xvlgICQwuoUwHk4tk&s=1oTgVOpul2y-AcCXej-tKg&i=lHhIvtApCRQ&m=Studio%20Mac&p=47117&h=192.0.2.10&h=fe80%3A%3A1%25en0&h=studio-mac.local
```

| Field | |
|---|---|
| `1` after the colon | version. Another one: "Update AV Gen on this iPhone" |
| `k` | the Mac's fingerprint, 32 bytes |
| `s` | the secret, 16 bytes. Good once, for 2 minutes |
| `i` | the Mac's id |
| `m` | the Mac's name, percent-encoded. For showing only |
| `p` | port |
| `h` | an address, 0 to 8 times. Try them all at the same time; the first that answers with the right fingerprint wins |

Ignore fields you don't know. A field that stands twice (except `h`) is a fault. The QR code is scanned **in the app**, or its text is pasted. Don't register `avgen-remote:` as a URL type: another app could do the same and receive the secret. There is no short code to type.

### 4.4 Pairing, step by step (settled; names and fields proposed)

1. Read the code. Connect. In the TLS verify block compare the fingerprint. If it is another one, stop at once and send nothing.
2. The Mac sends `hello` with the versions it speaks and a `nonce`. Choose 1. If 1 is not there, say which one needs an update: "Update AV Gen on this iPhone" when all the Mac's versions are higher, else "Update AV Gen on Studio Mac" (the Mac's name).
3. Make the two keys. Send `pair`, with the name from 2.2, within 5 seconds.
4. The Mac answers `pairing` and asks its owner. Show "Choose Allow on Studio Mac". This may take 2 minutes.
5. `paired` brings the device id and a **new** nonce. Store the Mac. Now throw the secret away.
6. Log in on the same connection with that nonce.

From `recordings/pairing.jsonl`:

```
Mac → {"draft": 5, "mac": "hebC_XttJXM", "nonce": "aRdVgG_yMkcJMdF-WgC2Vr0v0o_GJy35Cc27xRYjeuQ", "t": "hello", "v": [1]}
app → {"face_key": "BEVp-GfLXYQMu_u4KL-VzoqUAb0py-Jl5h61Nb7OV3N2K0hqylFxwRTrX-fa1_FFByP3VfYnFWreY0DBn-Wg3lY", "key": "BHwzMEtFRvn3aGK_mRiu23DvjgI6I0ooFs2ogXF7Dq_KExLbXrjAmuh5M7LOTwKh9M6NyY69DSOwwqIrxUFs8p0", "kind": "iphone", "name": "Ana's iPhone", "proof": "2mYWiFFoXbg_P400EBslwXkLDMs71ItZxEUdwSUzqyU", "t": "pair", "v": 1}
Mac → {"say": "Choose Allow on Studio Mac", "t": "pairing"}
Mac → {"device": "d_MCQJgs5kqemi4rA94Ga-lQ", "mac_name": "Studio Mac", "nonce": "eURSY7VQOxAgqPBFz9SpHCePPeeX4HdDZKseEOg5oXU", "t": "paired"}
app → {"device": "d_MCQJgs5kqemi4rA94Ga-lQ", "sig": "MEYCIQDcLLroYdeb32FNyYY_iEAEe3e7WccwaBPdT7_zp-i0kQIhAOqwPsflMu23Nv9pIHPDhczIKRsBKU6LHO8admQqDc_v", "t": "login", "v": 1}
```

### 4.5 Login

`hello` → `login` → `welcome` → the first state. Sign the nonce from this connection's `hello`. Nobody is asked and no Face ID is needed.

From `recordings/login.jsonl`:

```
Mac → {"draft": 5, "mac": "hebC_XttJXM", "nonce": "_1WuGhvNwYLt8N_x-2A4TWHfS95jf_Ybjx96TNYJF_o", "t": "hello", "v": [1]}
app → {"device": "d_MCQJgs5kqemi4rA94Ga-lQ", "sig": "MEUCIQDzOC3rE5aPByPQTPV99-pMTnXQE07B9ZqASs6c6j8K8QIgKBt9r3MsrnZKPHoia3q3V7-TRH0abz3AuI71L3pdONQ", "t": "login", "v": 1}
Mac → {"app": "1.2.0", "can": ["watch", "control"], "clock": 578, "epoch": "e_QAwtZMLhXx8", "link": "local", "mac_name": "Studio Mac", "name": "Ana's iPhone", "resumed": false, "seq": 5, "t": "welcome", "v": 1}
```

`epoch` changes when AV Gen on the Mac starts again. `clock` is the Mac's clock: milliseconds since this epoch began. `link` says how the Mac sees this connection.

### 4.6 When it fails

The Mac says `bye` with a reason and closes. Section 8 lists the reasons, 2.3 has the screen for each. After `removed` or `unknown_device` forget the Mac's device id and offer a new code. Never try again by itself after `bad_signature`, `unknown_device`, `removed` or `off`.

## 5. Messages

One JSON object in one WebSocket **text** message, UTF-8. `t` is the kind. Ignore fields you don't know; log and skip a kind you don't know. A missing field means "not there"; values are never `null`, except in a `state` change, where `null` takes something away. Durations end in `_ms`; `clock`, `since`, `received`, `time`, `last` and `prompt_open_until` are times on the Mac's clock (4.5), in ms; lengths and positions in a song are seconds.

Ids are made by the Mac for this epoch. Never build one, never keep one over an epoch. (A device id is the exception: it stays.)

### 5.1 From the app

| `t` | Fields (? = may be missing) |
|---|---|
| `pair` | `v`: `1`, `name`: text, 1 to 64 characters, `kind`: `iphone` or `ipad`, `key`: public key, `face_key`?: public key, `proof`: 32 bytes |
| `login` | `v`: `1`, `device`: text, `sig`: signature, `resume`?: { `epoch`: text, `seq`: whole number } |
| `sub` | `parts`: list of text, `rate`?: number 0.2 to 20, `meters`?: number 0 to 10, `id`?: text |
| `ping` | `id`?: text |
| `cmd` | `id`: text, `args`: object, `ttl`?: whole number 50 to 10000, `age`?: whole number, `seen`?: whole number, `quiet`?: true or false, `name`: a command of 7.2 |

### 5.2 From the Mac

| `t` | Fields (? = may be missing) |
|---|---|
| `hello` | `v`: list of whole number, `mac`: text, `nonce`: 32 bytes, `draft`?: whole number |
| `pairing` | `say`: text |
| `paired` | `device`: text, `mac_name`: text, `nonce`: 32 bytes |
| `welcome` | `v`: `1`, `app`: text, `mac_name`: text, `name`: text, `epoch`: text, `seq`: whole number, `resumed`: true or false, `can`: list of `watch` or `control` or `show` or `prompt` or `approve`, `link`: `wifi` or `cable` or `bluetooth` or `vpn` or `local`, `clock`: whole number |
| `state` | `seq`: whole number, `full`?: true or false, `more`?: true or false, `whole`?: list of text, `parts`: object |
| `meters` | `channels`: list of { `level`: number, `peak`: number }, `low`?: number, `mid`?: number, `high`?: number, `beat`?: true or false |
| `pong` | `id`?: text, `clock`: whole number, `busy_ms`: whole number |
| `done` | `id`: text, `seq`: whole number, `data`?: object, `replaced`?: true or false |
| `no` | `id`: text, `why`: one of section 8, `say`: text, `name`?: text, `retry_ms`?: whole number |
| `bye` | `why`: one of section 8, `say`: text, `retry_ms`?: whole number |

Binary messages are used only for pictures (5.4).

### 5.3 Each kind, once, from a run

```
app → {"face_key": "BEVp-GfLXYQMu_u4KL-VzoqUAb0py-Jl5h61Nb7OV3N2K0hqylFxwRTrX-fa1_FFByP3VfYnFWreY0DBn-Wg3lY", "key": "BHwzMEtFRvn3aGK_mRiu23DvjgI6I0ooFs2ogXF7Dq_KExLbXrjAmuh5M7LOTwKh9M6NyY69DSOwwqIrxUFs8p0", "kind": "iphone", "name": "Ana's iPhone", "proof": "2mYWiFFoXbg_P400EBslwXkLDMs71ItZxEUdwSUzqyU", "t": "pair", "v": 1}
app → {"device": "d_MCQJgs5kqemi4rA94Ga-lQ", "sig": "MEYCIQDcLLroYdeb32FNyYY_iEAEe3e7WccwaBPdT7_zp-i0kQIhAOqwPsflMu23Nv9pIHPDhczIKRsBKU6LHO8admQqDc_v", "t": "login", "v": 1}
app → {"id": "s1", "meters": 10, "parts": ["transport", "nonsense"], "rate": 5, "t": "sub"}
app → {"id": "p1", "t": "ping"}
app → {"args": {"id": "ctl_1", "value": 0.8}, "id": "c1", "name": "control.set", "t": "cmd"}
Mac → {"draft": 5, "mac": "hebC_XttJXM", "nonce": "aRdVgG_yMkcJMdF-WgC2Vr0v0o_GJy35Cc27xRYjeuQ", "t": "hello", "v": [1]}
Mac → {"say": "Choose Allow on Studio Mac", "t": "pairing"}
Mac → {"device": "d_MCQJgs5kqemi4rA94Ga-lQ", "mac_name": "Studio Mac", "nonce": "eURSY7VQOxAgqPBFz9SpHCePPeeX4HdDZKseEOg5oXU", "t": "paired"}
Mac → {"app": "1.2.0", "can": ["watch", "control"], "clock": 561, "epoch": "e_QAwtZMLhXx8", "link": "local", "mac_name": "Studio Mac", "name": "Ana's iPhone", "resumed": false, "seq": 3, "t": "welcome", "v": 1}
Mac → {"full": true, "parts": {"access": {"can": ["watch", "control"]}, "app": {"version": "1.2.0", "window": "open"}, "audio": {"channels": 2, "input": "Studio interface", "input_open": false, "latency_ms": 18, "source": "song", "tempo": 118}, "camera": {"fov": 42, "name": "Main", "position": [0, 2.5, 14]}, "controls": {"ctl_1": {"digits": 2, "kind": "slider", "label": "Glow", "max": 1, "min": 0, "pos": 0, "value": 0.62}, "ctl_2": {"digits": 2, "kind": "slider", "label": "Fog", "max": 1, "min": 0, "pos": 1, "value": 0.3}, "ctl_3": {"digits": 2, "kind": "slider", "label": "Camera …
Mac → {"beat": false, "channels": [{"level": -90, "peak": -90}, {"level": -90, "peak": -90}], "high": 0, "low": 0, "mid": 0, "t": "meters"}
Mac → {"busy_ms": 0, "clock": 2016, "t": "pong"}
Mac → {"id": "c1", "seq": 3, "t": "done"}
Mac → {"id": "c3", "say": "This value is not possible.", "t": "no", "why": "bad_value"}
Mac → {"say": "The login was not right.", "t": "bye", "why": "bad_signature"}
```

`pairing` stands for "waiting for Allow". A line that ends in … is cut; the recordings have the whole of it.

### 5.4 Pictures (planned)

The answer to `picture.get` gives `transfer`, `bytes`, `type` and `hash`. Then come binary messages: 4 bytes transfer number, 4 bytes offset (both most significant first), then up to 16,384 bytes of the picture. When all bytes are there, compare the SHA-256 with `hash`. At most 40 KB over Bluetooth.

## 6. State

### 6.1 How it works (proposed)

After `welcome` the Mac sends everything this device may see, and after that only what changes. The app never asks for a value.

- `full: true` begins a whole new state: forget the old one. It may come in several messages; all but the last have `more: true`.
- `parts` is joined into what you have by JSON Merge Patch (RFC 7396): objects are joined field by field, lists and plain values are replaced, `null` takes a field or a whole part away.
- A part named in `whole` replaces the old part instead of being joined.
- `seq` counts the changes. Remember it only after a message without `more`. It is the number for `resume` and for `seen`.
- `RemoteState` in `JSON.swift` does this in a few lines; `vectors/state-join.json` tests it.

**Show a value as live only while the connection is alive.** If a command is under way, a slider may show the finger's value; when the answer or the next state is there, the Mac's value wins.

### 6.2 Choosing parts and rates

`sub` replaces the whole choice: `parts`, `rate` (state messages a second, 0.2 to 20), `meters` (a second, 0 to 10). **These rates are the most you get.** The Mac sends less when nothing changes, and it may send less during a show, because the picture comes first. Few or late messages are no fault: only silence means that the connection is lost (section 9). Without `sub`: all allowed parts, at most 10 a second, no meters. Ask for meters only while they are on the screen. Ask for a low rate when the app goes to the background, then close.

### 6.3 The parts

| Part | Needs | Status | What it is | Fields (? = may be missing) |
|---|---|---|---|---|
| `app` | `watch` | proposed | What AV Gen on the Mac is doing as a whole. | `version`: text, `window`: `open` or `minimised`, `wait`?: `agent_working` or `take_playing` |
| `access` | `watch` | proposed | What this device may do. It changes at once when a switch changes at the Mac. | `can`: list of `watch` or `control` or `show` or `prompt` or `approve`, `prompt_ends`?: whole number, `prompt_open_until`?: whole number |
| `project` | `watch` | proposed | The open project, its scene, and the one that is loading. | `id`?: id, `name`?: text, `unsaved`?: true or false, `scene`?: text, `states`?: list of { `id`: id, `name`: text }, `presets`?: list of { `id`: id, `name`: text }, `loading`?: { `id`: id, `name`: text, `part`?: number 0 to 1 }, `load_error`?: { `name`: text, `say`: text } |
| `show` | `watch` | proposed | Whether a show is running, and since when. mac_asks: a question that waits at the Mac; the field goes away when it is answered. | `on`: true or false, `since`?: whole number, `mac_asks`?: text |
| `projection` | `watch` | proposed | Whether the picture is on a display, and on which. | `on`: true or false, `display`?: text, `found`?: true or false |
| `set_list` | `watch` | proposed | The projects of the set list, in order. | `items`: list of { `id`: id, `name`: text, `state`: `ready` or `missing`, `first_time`?: true or false }, `current`?: id |
| `transport` | `watch` | proposed | Play state and position. See 6.4 for the running position. | `state`: `stopped` or `playing` or `paused`, `at`: number, `clock`: whole number, `length`?: number, `loop`?: true or false |
| `controls` | `watch` | proposed | The project's own controls, by id, at most 32. pos gives the order. | object by id: { `pos`?: whole number, `label`?: text, `kind`?: `slider` or `switch` or `button` or `choices`, `value`?: number, `min`?: number, `max`?: number, `digits`?: whole number 0 to 6, `choices`?: list of { `name`: text, `value`: number }, `by`?: { `who`: `mac` or `you` or `other`, `name`?: text }, `held`?: { `who`: `mac` or `you` or `other`, `name`?: text } } |
| `audio` | `watch` | proposed | What the picture listens to. | `source`: `song` or `input` or `none`, `input`?: text, `input_open`?: true or false, `channels`?: whole number, `tempo`?: number, `latency_ms`?: number |
| `midi` | `watch` | proposed | MIDI devices, the last activity, and whether a clock comes in. | `devices`?: list of { `name`: text, `on`: true or false }, `last`?: whole number, `clock_in`?: true or false |
| `camera` | `watch` | proposed | Where the camera is. Shown only; nothing moves it from here. | `name`?: text, `position`?: list of number, `fov`?: number |
| `performance` | `watch` | proposed | The numbers of the Perform page, at most once a second. | `fps`?: number, `frame_ms`?: number, `gpu_ms`?: number, `dropped`?: whole number, `even`?: number, `longest_ms`?: number, `memory_mb`?: number, `cpu`?: number, `width`?: whole number, `height`?: whole number, `quality`?: text |
| `devices` | `watch` | proposed | Who is connected. | `items`: list of { `name`: text, `kind`: `iphone` or `ipad`, `link`: `wifi` or `cable` or `bluetooth` or `vpn` or `local`, `you`?: true or false } |
| `conversation` | `prompt` | planned | The last entries, and a question if there is one. Only while writing is open. | `working`?: true or false, `entries`?: object by id: { `n`: whole number, `who`: `you` or `orchestrator` or `agent` or `program`, `name`?: text, `text`: text, `time`?: whole number, `cut`?: true or false, `pictures`?: list of id }, `question`?: { `id`: id, `text`: text, `options`?: list of { `id`: id, `text`: text, `mac_only`?: true or false }, `words`?: true or false, `mac_only`?: true or false } |
| `messages` | `approve` | planned | How many messages wait. The app shows a dot, never the number, on its tab. | `waiting`: whole number |

Each part, from a run:

```
"app": {"version": "1.2.0", "window": "open"}
"access": {"can": ["watch", "control"]}
"project": {"id": "prj_1", "name": "Night Harbor", "presets": [{"id": "pre_1", "name": "Soft"}, {"id": "pre_2", "name": "Hard light"}], "scene": "Harbor", "states": [{"id": "sta_1", "name": "Calm"}, {"id": "sta_2", "name": "Storm"}], "unsaved": false}
"show": {"on": false}
"projection": {"display": "Studio Display", "found": true, "on": false}
"set_list": {"current": "prj_1", "items": [{"id": "prj_1", "name": "Night Harbor", "state": "ready"}, {"id": "prj_2", "name": "Glass Garden", "state": "ready"}, {"id": "prj_3", "name": "Tidal", "state": "missing"}, {"id": "prj_4", "name": "Paper Birds", "state": "ready"}, {"id": "prj_5", "name": "Last Train", "state": "ready"}]}
"transport": {"at": 0, "clock": 579, "length": 252, "loop": true, "state": "stopped"}
"controls": {"ctl_1": {"digits": 2, "kind": "slider", "label": "Glow", "max": 1, "min": 0, "pos": 0, "value": 0.62}, "ctl_2": {"digits": 2, "kind": "slider", "label": "Fog", "max": 1, "min": 0, "pos": 1, "value": 0.3}, "ctl_3": {"digits": 2, "kind": "slider", "label": "Camera speed", "max": 2, "min": 0, "pos": 2, "value": 1}, "ctl_4": {"choices": [{"name": "Dusk", "value": 0}, {"name": "Harbor", "value": 0.5}, {"name": "Neon", "value": 1}], "kind": "choices", "label": "Look", "pos": 3, "value": 0.5}, "ctl_5": {"kind": "switch", "label": "Rain", "pos": 4, "value": 1}, "ctl_6": {"kind": "button", "label": "Flash", "pos": 5, "value": 0}, "ctl_7": {"kind": "button", "label": "Next look", "pos": 6, "value": 0}}
"audio": {"channels": 2, "input": "Studio interface", "input_open": false, "latency_ms": 18, "source": "song", "tempo": 118}
"midi": {"clock_in": false, "devices": [{"name": "Pad controller", "on": true}], "last": 0}
"camera": {"fov": 42, "name": "Main", "position": [0, 2.5, 14]}
"performance": {"cpu": 38, "dropped": 0, "even": 99, "fps": 60.1, "frame_ms": 15.8, "gpu_ms": 6.2, "height": 2160, "longest_ms": 17, "memory_mb": 2140, "quality": "High", "width": 3840}
"devices": {"items": [{"kind": "iphone", "link": "local", "name": "Ana's iPhone", "you": true}]}
"conversation": {"entries": {"ent_1": {"n": 0, "text": "The lamp is too sharp. Spread it, and let the fog breathe with the bass.", "time": 0, "who": "you"}, "ent_2": {"n": 1, "pictures": ["pic_1"], "text": "The lamp is wider now and has no hard edge. The fog thickens on each bass note.", "time": 0, "who": "orchestrator"}}, "working": false}
"messages": {"waiting": 0}
```

### 6.4 The running position

While `state` is `playing`, the Mac doesn't send the position again and again. Work it out:

```
position = at + (clock now − clock) / 1000        and modulo length when loop is true
```

Get "clock now" from `welcome.clock` and every `pong.clock`: remember the Mac's clock and your own time when it came, minus half the round trip. In the test the result was within 0.15 s. The Mac sends `transport` again on every change and about every 5 seconds.

### 6.5 Meters

Levels are dBFS, −90 for silence; show −60 to 0. Rise in about 50 ms, fall 22 dB a second. `low`, `mid`, `high` are 0 to 1. Meters have no number and are never repeated: if one is missing, draw the next.

## 7. Commands

### 7.1 Sending one (proposed)

| Field | |
|---|---|
| `id` | made by the app, 1 to 40 letters, digits, `-`, `_`. A new one for each thing the person does |
| `name`, `args` | see the table |
| `seen` | the last `seq` you joined. Required where the table says so: the Mac refuses with `changed` if somebody else changed that part since |
| `ttl` | how long the command is good, 50 to 10,000 ms. Without it 2,000, and 250 for `control.set` |
| `age` | ms since the person's touch. Only when you send a command again after a broken connection |
| `quiet` | `true`: answer only if refused |

Each command gets one answer: `done` or `no`. **`done` says that the Mac did it; what it looks like now comes as state.** Answers can come after later state messages.

**A command runs once.** The Mac keeps its answers for 2 minutes. If the connection breaks before the answer, log in again and send the same command with the **same id** and `age`. If it ran, you get the first answer. If not, and it is too old, you get `expired`. Never send sliders or `control.press` again. Never repeat a command by itself for any other reason.

**Sliders:** at most 30 a second, 10 over Bluetooth. Send moves with `quiet: true` and the last one, when the finger lifts, without it. A newer value takes the place of one that still waits; that one gets `done` with `replaced: true`.

**Buttons** are held: `control.press` when the finger goes down, `control.release` when it lifts, also when the touch is canceled or the app goes to the background. If the connection breaks, the Mac lets go of them.

**While a project loads** every command except `open.cancel`, `show.stop` and `projection.stop` is refused with `loading`.

### 7.2 All commands

| Command | Needs | `args` | `seen` | Status | What it does | Its own refusals |
|---|---|---|---|---|---|---|
| `play` | `control` | — | required | proposed | Play from the position. | `minimised` |
| `pause` | `control` | — | — | proposed | Pause. The position stays. | — |
| `stop` | `control` | — | — | proposed | Stop and go back to the start. It does not end a show. | — |
| `seek` | `control` | `at`: number | — | proposed | Go to this second. A place after the end is refused. | `bad_value` |
| `control.set` | `control` | `id`: id, `value`: number | — | proposed | Set a slider, a switch (0 or 1) or a choice (the value of one of its choices). | `unknown_id`, `wrong_kind`, `bad_value`, `held_at_mac`, `held_by_device` |
| `control.press` | `control` | `id`: id | — | proposed | Hold a button down. | `unknown_id`, `wrong_kind`, `held_at_mac`, `held_by_device` |
| `control.release` | `control` | `id`: id | — | proposed | Let it go. Letting go of a button that is not held is done, not an error. | `unknown_id`, `wrong_kind` |
| `scene_state.go` | `control` | `id`: id | — | proposed | Go to one of the project's scene states. | `unknown_id` |
| `preset.recall` | `control` | `id`: id | — | proposed | Recall one of the project's presets. | `unknown_id` |
| `cue` | `control` | `id`: id, `unsaved`?: `save` | required | proposed | Open this project of the set list. Done means that loading has begun. | `unknown_id`, `changed`, `missing_file`, `unsaved`, `unsaved_in_show` |
| `cue.next` | `control` | `unsaved`?: `save` | required | proposed | Open the next project of the set list. | `end_of_list`, `changed`, `missing_file`, `unsaved`, `unsaved_in_show` |
| `cue.previous` | `control` | `unsaved`?: `save` | required | proposed | Open the previous one. | `end_of_list`, `changed`, `missing_file`, `unsaved`, `unsaved_in_show` |
| `open.cancel` | `control` | — | — | proposed | Stop loading; the project that was open stays. Nothing loading: done. | — |
| `show.prepare` | `show` | `sound`?: `song` or `input` | — | proposed | Look before the start: what is ready and what is not, and a ticket for 15 seconds. Changes nothing. Gives: `ticket`: id, `ready`: true or false, `ends_ms`: whole number, `sound`?: `song` or `input`, `can_use_song`?: true or false, `unsaved`: true or false, `can_save`: true or false, `checks`: list of { `what`: `project` or `display` or `sound` or `agent` or `renders` or `microphone` or `window`, `state`: `ok` or `info` or `warning` or `blocker`, `say`: text, `name`?: text }. | `show_on` |
| `show.start` | `show` | `ticket`: id, `save`?: true or false | required | proposed | Start the show that was looked at. save: `true` saves the project first, `false` starts with unsaved changes. Needed when there are any. The answer comes after the save. | `ticket_over`, `changed`, `not_ready`, `unsaved`, `show_on`, `minimised` |
| `show.stop` | `show` | — | — | proposed | Stop the show. Playback stops and goes to the start. | `show_off` |
| `projection.start` | `show` | — | required | proposed | Open the picture on the display that was chosen at the Mac. | `display_missing`, `changed` |
| `projection.stop` | `show` | — | — | proposed | Close it. Not projecting: done. | — |
| `face.challenge` | `prompt` or `approve` | — | — | proposed | Ask for a fresh random value to sign with the Face ID key. Good once, for 60 seconds. Gives: `challenge`: 32 bytes, `ends_ms`: whole number. | `no_face_key` |
| `prompt.unlock` | `prompt` | `sig`: signature | — | planned | Open writing for 10 minutes. Gives: `open_ms`: whole number. | `no_challenge`, `bad_signature`, `no_face_key` |
| `prompt.lock` | `prompt` | — | — | planned | Close writing now. | — |
| `prompt.send` | `prompt` | `text`: text, 1 to 4,000 characters | — | planned | Write to the orchestrator. | `locked`, `too_soon`, `daily_limit` |
| `prompt.stop` | `prompt` | — | — | planned | Stop what the orchestrator is doing. | `locked` |
| `prompt.answer` | `prompt` | `question`: id, `option`?: id, `text`?: text, 1 to 4,000 characters | — | planned | Answer a question: one of its options, or words when it allows them. | `locked`, `question_over`, `mac_only`, `bad_value` |
| `picture.get` | `prompt` | `id`: id | — | planned | Ask for a small result picture of the conversation. Gives: `transfer`: whole number, `bytes`: whole number, `type`: `image/jpeg`, `hash`: 32 bytes. | `locked`, `unknown_id` |
| `door.list` | `approve` | — | — | planned | The messages that wait, and what became of the last 20. Gives: `waiting`: list of { `id`: id, `from`: { `name`: text, `signer`?: text, `known`: true or false }, `state`: `waiting` or `approved` or `sent` or `finished` or `declined` or `expired` or `closed`, `received`: whole number }, `earlier`: list of { `id`: id, `from`: { `name`: text, `signer`?: text, `known`: true or false }, `state`: `waiting` or `approved` or `sent` or `finished` or `declined` or `expired` or `closed`, `received`: whole number }. | — |
| `door.read` | `approve` | `id`: id | — | planned | The whole text of one message. Gives: `id`: id, `text`: text, `hash`: 32 bytes, `from`: { `name`: text, `signer`?: text, `known`: true or false }, `received`: whole number, `hidden`?: list of { `at`: whole number, `length`: whole number, `name`: text, `code`: text }. | `unknown_id` |
| `door.approve` | `approve` | `id`: id, `hash`: 32 bytes, `sig`: signature | — | planned | Approve exactly this text, once. | `unknown_id`, `not_read`, `hash_mismatch`, `message_over`, `no_challenge`, `bad_signature`, `no_face_key` |
| `door.decline` | `approve` | `id`: id | — | planned | Decline it. | `unknown_id`, `message_over` |
| `door.block` | `approve` | `id`: id | — | planned | Block the program that sent it. What it has waiting is declined. Only the Mac can unblock. | `unknown_id` |

Everything not in this table is refused. The Mac will never offer files, settings, other permissions, pairing another device, or opening a microphone from here.

Every command can also be refused with: `not_allowed`, `unknown_command`, `bad_args`, `id_reused`, `too_fast`, `busy`, `expired`, `loading`, `agent_working`, `take_playing`, `failed`.

### 7.3 Each command, from a run

```
app → {"args": {}, "id": "c21", "name": "play", "seen": 23, "t": "cmd"}
Mac → {"id": "c21", "seq": 26, "t": "done"}

app → {"args": {}, "id": "c22", "name": "pause", "t": "cmd"}
Mac → {"id": "c22", "seq": 31, "t": "done"}

app → {"args": {}, "id": "c29", "name": "stop", "t": "cmd"}
Mac → {"id": "c29", "seq": 35, "t": "done"}

app → {"args": {"at": 60}, "id": "c23", "name": "seek", "t": "cmd"}
Mac → {"id": "c23", "seq": 32, "t": "done"}

app → {"args": {"id": "ctl_1", "value": 0.8}, "id": "c1", "name": "control.set", "t": "cmd"}
Mac → {"id": "c1", "seq": 3, "t": "done"}

app → {"args": {"id": "ctl_6"}, "id": "c8", "name": "control.press", "t": "cmd"}
Mac → {"id": "c8", "seq": 9, "t": "done"}

app → {"args": {"id": "ctl_6"}, "id": "c9", "name": "control.release", "t": "cmd"}
Mac → {"id": "c9", "seq": 11, "t": "done"}

app → {"args": {"id": "sta_2"}, "id": "c18", "name": "scene_state.go", "t": "cmd"}
Mac → {"id": "c18", "seq": 24, "t": "done"}

app → {"args": {"id": "pre_1"}, "id": "c19", "name": "preset.recall", "t": "cmd"}
Mac → {"id": "c19", "seq": 25, "t": "done"}

app → {"args": {"id": "prj_2"}, "id": "c1", "name": "cue", "seen": 2, "t": "cmd"}
Mac → {"id": "c1", "seq": 3, "t": "done"}

app → {"args": {}, "id": "c11", "name": "cue.next", "seen": 18, "t": "cmd"}
Mac → {"id": "c11", "seq": 19, "t": "done"}

app → {"args": {}, "id": "c4", "name": "cue.previous", "seen": 7, "t": "cmd"}
Mac → {"id": "c4", "seq": 8, "t": "done"}

app → {"args": {}, "id": "c5", "name": "open.cancel", "t": "cmd"}
Mac → {"id": "c5", "seq": 9, "t": "done"}

app → {"args": {}, "id": "c1", "name": "show.prepare", "t": "cmd"}
Mac → {"data": {"can_save": true, "can_use_song": true, "checks": [{"name": "Night Harbor", "say": "Unsaved", "state": "warning", "what": "project"}, {"name": "Studio Display", "say": "Studio Display", "state": "ok", "what": "display"}, {"say": "The song", "state": "ok", "what": "sound"}, {"say": "Not working", "state": "ok", "what": "agent"}, {"say": "None", "state": "ok", "what": "renders"}], "ends_ms": 15000, "ready": true, "sound": "song", "ticket": "tkt_jeZHmIQ_", "unsaved": true}, "id": "c1", "seq": 3, "t": "done"}

app → {"args": {"save": true, "ticket": "tkt_jeZHmIQ_"}, "id": "c2", "name": "show.start", "seen": 2, "t": "cmd"}
Mac → {"id": "c2", "seq": 5, "t": "done"}

app → {"args": {}, "id": "c7", "name": "show.stop", "t": "cmd"}
Mac → {"id": "c7", "seq": 11, "t": "done"}

app → {"args": {}, "id": "c5", "name": "projection.start", "seen": 7, "t": "cmd"}
Mac → {"id": "c5", "seq": 9, "t": "done"}

app → {"args": {}, "id": "c6", "name": "projection.stop", "t": "cmd"}
Mac → {"id": "c6", "seq": 10, "t": "done"}

app → {"args": {}, "id": "c25", "name": "face.challenge", "t": "cmd"}
Mac → {"data": {"challenge": "vDXBL4Qin4YElfE4IxjGlHVW3RM1yyY9U43Px6Q9coY", "ends_ms": 60000}, "id": "c25", "seq": 7, "t": "done"}

app → {"args": {"sig": "MEUCIQCC1JSDa-nMRzpLAjCMxXV9dqv7h0OxAEmcippJ3KXTKwIgXvDY2VZVeUFUsv5YMNuwuuy9V0TIKz9PixCMy38jBu4"}, "id": "c3", "name": "prompt.unlock", "t": "cmd"}
Mac → {"data": {"open_ms": 600000}, "id": "c3", "seq": 3, "t": "done"}

app → {"args": {}, "id": "c14", "name": "prompt.lock", "t": "cmd"}
Mac → {"id": "c14", "seq": 5, "t": "done"}

app → {"args": {"text": "Make the lamp a little warmer."}, "id": "c4", "name": "prompt.send", "t": "cmd"}
Mac → {"id": "c4", "seq": 5, "t": "done"}

app → {"args": {}, "id": "c13", "name": "prompt.stop", "t": "cmd"}
Mac → {"id": "c13", "seq": 11, "t": "done"}

app → {"args": {"option": "opt_2", "question": "qst_1"}, "id": "c9", "name": "prompt.answer", "t": "cmd"}
Mac → {"id": "c9", "seq": 9, "t": "done"}

app → {"args": {"id": "pic_1"}, "id": "c12", "name": "picture.get", "t": "cmd"}
Mac → {"data": {"bytes": 45945, "hash": "LWFz2G_ck0s6W3qLksBGnGMs6EyHWNuP6oCtXnd-9u4", "transfer": 1, "type": "image/jpeg"}, "id": "c12", "seq": 10, "t": "done"}

app → {"args": {}, "id": "c21", "name": "door.list", "t": "cmd"}
Mac → {"data": {"earlier": [], "waiting": []}, "id": "c21", "seq": 6, "t": "done"}

app → {"args": {"id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ"}, "id": "c4", "name": "door.read", "t": "cmd"}
Mac → {"data": {"from": {"known": true, "name": "Claude Code", "signer": "Anthropic"}, "hash": "C4vdvThcuWuZGb7H4jivZBklKHoY_jl00a76q8-jbyQ", "hidden": [{"at": 37, "code": "U+200B", "length": 1, "name": "zero width space"}, {"at": 62, "code": "U+202E", "length": 1, "name": "right to left"}], "id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ", "received": 14, "text": "Please use the palette from the brief\u200b and keep the lamp warm.\u202e Thanks."}, "id": "c4", "seq": 4, "t": "done"}

app → {"args": {"hash": "C4vdvThcuWuZGb7H4jivZBklKHoY_jl00a76q8-jbyQ", "id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ", "sig": "MEUCIDBwfDwAouPD49VB9yYtmAS8odxEsJDjZjoD6-vGhhvlAiEAjICH6cJbfew7X-C8iHjHbz1i6EgLfzeH1nUcOkNOFP0"}, "id": "c12", "name": "door.approve", "t": "cmd"}
Mac → {"id": "c12", "seq": 5, "t": "done"}

app → {"args": {"id": "msg_miABhoj6ECSlIjBb282reg"}, "id": "c16", "name": "door.decline", "t": "cmd"}
Mac → {"id": "c16", "seq": 7, "t": "done"}

app → {"args": {"id": "msg_y2M6xUVzDEWH8fit8aAwRA"}, "id": "c18", "name": "door.block", "t": "cmd"}
Mac → {"id": "c18", "seq": 9, "t": "done"}
```

### 7.4 A change of project

`cue` is `done` when loading **begins**. `project.loading` has the name while it loads. Then `project.id` changes, or `project.load_error` says what went wrong and the old project stays. If the open project has unsaved changes the Mac refuses with `unsaved`. Ask: **Save and switch** or **Cancel**. Save and switch sends the cue again with a new id and `"unsaved": "save"`. The answer comes after the save. If the save fails, or the project was never saved, the answer is `failed` with the reason, and the project stays open. There is no "Don't save" on the phone. During a show nothing is saved, so the answer is `unsaved_in_show`.

From `recordings/cue-unsaved.jsonl`:

```
app → {"args": {"id": "prj_4"}, "id": "c9", "name": "cue", "seen": 14, "t": "cmd"}
Mac → {"id": "c9", "say": "The open project has unsaved changes.", "t": "no", "why": "unsaved"}
app → {"args": {"id": "prj_4", "unsaved": "save"}, "id": "c10", "name": "cue", "seen": 14, "t": "cmd"}
Mac → {"id": "c10", "seq": 16, "t": "done"}
Mac → {"parts": {"performance": {"fps": 60.4}, "project": {"loading": {"id": "prj_4", "name": "Paper Birds"}, "unsaved": false}}, "seq": 16, "t": "state"}
Mac → {"parts": {"controls": {"ctl_1": null, "ctl_2": null, "ctl_21": {"digits": 2, "kind": "slider", "label": "Wind", "max": 1, "min": 0, "pos": 0, "value": 0.4}, "ctl_22": {"kind": "button", "label": "Flock", "pos": 1, "value": 0}, "ctl_3": null, "ctl_4": null, "ctl_5": null, "ctl_6": null, "ctl_7": null}, "project": {"id": "prj_4", "loading": null, "name": "Paper Birds", "presets": [], "scene": "Sky", "states": []}, "set_list": {"current": "prj_4"}, "transport": {"clock": 2656}}, "seq": 18, "t": "state"}
```

### 7.5 Starting and stopping the show

1. `show.prepare` changes nothing. It gives the checks and a ticket for 15 seconds. `state` of a check is `ok`, `info`, `warning` or `blocker`. With one blocker `ready` is false.
2. Show the checks, and the choice for unsaved changes (the first table below).
3. The person **holds for 1 second**. Then send `show.start` with the ticket. When the ticket is over, ask again and show the new answer before a new hold.
4. **Wait for the answer, however long it takes.** With `"save": true` show "Saving", grayed, where the button was, until `done` or `no` is there. A big project can take many seconds. The 15 seconds of the ticket and the command's `ttl` count when the command arrives at the Mac, not when the save is done. While it saves, a cue, `show.prepare` and a second `show.start` are refused with `busy`.
5. The start can still be refused, and then **no show is running** (the second table). Every `show.start` uses up its ticket, also a refused one: call `show.prepare` again.
6. To stop, the person **holds for 2 seconds**; the same for `projection.start` (1 second) and `projection.stop` (2 seconds). The hold is the app's job: the Mac can't see it. Use no Face ID here; it may fail in a dark hall.

| `unsaved` | `can_save` | Show | Send as `save` |
|---|---|---|---|
| false | any | nothing | nothing |
| true | true | "Save Night Harbor first", on by default | `true` if it is on, `false` if the person turned it off |
| true | false | no offer to save. The project was never saved, and only the Mac can choose a place for it. The check's `say` has the words | `false` |

| Refused with | Because |
|---|---|
| `unsaved` | there are unsaved changes and `save` was left out. The Mac never starts with unsaved work unless it was told to |
| `failed` | the save failed, or the view at the Mac can't change to Full. Show `say`; it has the reason. If only the view failed, the project is saved |
| `not_ready`, `not_allowed` | something changed before the start, perhaps while it was saving |

A phone can start a show that listens to an input only if that input is already open at the Mac. The show and the projection are two things: stopping the show doesn't close the projection, and the projection can be started and stopped without a show (2.1). **If the phone is lost the show goes on.** After a stop the Mac may ask something of its own; `show.mac_asks` has the words (2.5). It can only be answered at the Mac.

From `recordings/projection-without-show.jsonl`:

```
app → {"args": {}, "id": "c9", "name": "projection.start", "seen": 11, "t": "cmd"}
Mac → {"id": "c9", "seq": 12, "t": "done"}
Mac → {"parts": {"performance": {"fps": 60.1}, "projection": {"on": true}}, "seq": 12, "t": "state"}
app → {"args": {}, "id": "c10", "name": "projection.stop", "t": "cmd"}
Mac → {"id": "c10", "seq": 13, "t": "done"}
Mac → {"parts": {"projection": {"on": false}}, "seq": 13, "t": "state"}
```

From `recordings/show-start.jsonl`:

```
app → {"args": {}, "id": "c1", "name": "show.prepare", "t": "cmd"}
Mac → {"data": {"can_save": true, "can_use_song": true, "checks": [{"name": "Night Harbor", "say": "Unsaved", "state": "warning", "what": "project"}, {"name": "Studio Display", "say": "Studio Display", "state": "ok", "what": "display"}, {"say": "The song", "state": "ok", "what": "sound"}, {"say": "Not working", "state": "ok", "what": "agent"}, {"say": "None", "state": "ok", "what": "renders"}], "ends_ms": 15000, "ready": true, "sound": "song", "ticket": "tkt_jeZHmIQ_", "unsaved": true}, "id": "c1", "seq": 3, "t": "done"}
app → {"args": {"save": true, "ticket": "tkt_jeZHmIQ_"}, "id": "c2", "name": "show.start", "seen": 2, "t": "cmd"}
Mac → {"id": "c2", "seq": 5, "t": "done"}
Mac → {"parts": {"show": {"on": true, "since": 14}, "transport": {"clock": 53}}, "seq": 6, "t": "state"}
```

From `recordings/show-not-ready.jsonl`:

```
app → {"args": {}, "id": "c20", "name": "show.prepare", "t": "cmd"}
Mac → {"data": {"can_save": true, "can_use_song": true, "checks": [{"name": "Night Harbor", "say": "Saved", "state": "ok", "what": "project"}, {"name": "Studio Display", "say": "Studio Display", "state": "ok", "what": "display"}, {"say": "The song", "state": "ok", "what": "sound"}, {"say": "Working", "state": "blocker", "what": "agent"}, {"say": "None", "state": "ok", "what": "renders"}], "ends_ms": 15000, "ready": false, "sound": "song", "ticket": "tkt_mvQe38uD", "unsaved": false}, "id": "c20", "seq": 25, "t": "done"}
```

Unsaved work and no word about it, then started unsaved on purpose:

From `recordings/show-unsaved.jsonl`:

```
app → {"args": {}, "id": "c4", "name": "show.prepare", "t": "cmd"}
Mac → {"data": {"can_save": true, "can_use_song": true, "checks": [{"name": "Night Harbor", "say": "Unsaved", "state": "warning", "what": "project"}, {"name": "Studio Display", "say": "Studio Display", "state": "ok", "what": "display"}, {"say": "The song", "state": "ok", "what": "sound"}, {"say": "Not working", "state": "ok", "what": "agent"}, {"say": "None", "state": "ok", "what": "renders"}], "ends_ms": 15000, "ready": true, "sound": "song", "ticket": "tkt_szVXpSTZ", "unsaved": true}, "id": "c4", "seq": 5, "t": "done"}
app → {"args": {"ticket": "tkt_szVXpSTZ"}, "id": "c5", "name": "show.start", "seen": 2, "t": "cmd", "ttl": 5000}
Mac → {"id": "c5", "say": "The open project has unsaved changes.", "t": "no", "why": "unsaved"}
Mac → {"parts": {"project": {"unsaved": true}, "transport": {"clock": 58}}, "seq": 6, "t": "state"}
app → {"args": {"save": true, "ticket": "tkt_szVXpSTZ"}, "id": "c6", "name": "show.start", "seen": 6, "t": "cmd", "ttl": 5000}
Mac → {"id": "c6", "say": "The check is too old.", "t": "no", "why": "ticket_over"}
app → {"args": {}, "id": "c7", "name": "show.prepare", "t": "cmd"}
```

A save that fails:

From `recordings/show-save-failed.jsonl`:

```
app → {"args": {"save": true, "ticket": "tkt_u4tOvdSn"}, "id": "c11", "name": "show.start", "seen": 7, "t": "cmd", "ttl": 5000}
Mac → {"id": "c11", "say": "The project could not be saved.", "t": "no", "why": "failed"}
```

A save that takes longer than the ticket:

From `recordings/show-slow-save.jsonl`:

```
app → {"args": {"save": true, "ticket": "tkt_Ek8a5ojO"}, "id": "c21", "name": "show.start", "seen": 27, "t": "cmd", "ttl": 1000}
app → {"args": {"unsaved": "save"}, "id": "c22", "name": "cue.next", "seen": 29, "t": "cmd"}
Mac → {"id": "c22", "say": "The Mac is busy.", "t": "no", "why": "busy"}
Mac → {"id": "c21", "seq": 34, "t": "done"}
Mac → {"parts": {"project": {"unsaved": false}, "show": {"on": true, "since": 18809}}, "seq": 35, "t": "state"}
```

A project that was never saved:

From `recordings/show-never-saved.jsonl`:

```
app → {"args": {}, "id": "c14", "name": "show.prepare", "t": "cmd"}
Mac → {"data": {"can_save": false, "can_use_song": true, "checks": [{"name": "Night Harbor", "say": "Never saved", "state": "warning", "what": "project"}, {"name": "Studio Display", "say": "Studio Display", "state": "ok", "what": "display"}, {"say": "The song", "state": "ok", "what": "sound"}, {"say": "Not working", "state": "ok", "what": "agent"}, {"say": "None", "state": "ok", "what": "renders"}], "ends_ms": 15000, "ready": true, "sound": "song", "ticket": "tkt_eTyxSTOr", "unsaved": true}, "id": "c14", "seq": 10, "t": "done"}
```

### 7.6 Writing to the orchestrator (planned)

Ask for `face.challenge`, sign it with the Face ID key, send `prompt.unlock`. Writing is open for 10 minutes; `access.prompt_open_until` has the end, as a `clock` value. Only then does part `conversation` come. Lock again when the app leaves the screen. At most 4,000 characters, one message in 5 seconds, 60 a day. `access.prompt_ends` is when the permission turns itself off, in seconds since 1970.

A question is answered with one of its options, or with words if `words` is true. `mac_only` on a question or on one option: show it without a button, and say "Answer at the Mac".

From `recordings/writing.jsonl`:

```
app → {"args": {}, "id": "c2", "name": "face.challenge", "t": "cmd"}
Mac → {"data": {"challenge": "pg2ObmP3uYVOGELjNI1h2gJxK0fsz9B7FlOx7NwRmao", "ends_ms": 60000}, "id": "c2", "seq": 2, "t": "done"}
app → {"args": {"sig": "MEUCIQCC1JSDa-nMRzpLAjCMxXV9dqv7h0OxAEmcippJ3KXTKwIgXvDY2VZVeUFUsv5YMNuwuuy9V0TIKz9PixCMy38jBu4"}, "id": "c3", "name": "prompt.unlock", "t": "cmd"}
Mac → {"data": {"open_ms": 600000}, "id": "c3", "seq": 3, "t": "done"}
Mac → {"parts": {"access": {"prompt_open_until": 600015}, "conversation": {"entries": {"ent_1": {"n": 0, "text": "The lamp is too sharp. Spread it, and let the fog breathe with the bass.", "time": 0, "who": "you"}, "ent_2": {"n": 1, "pictures": ["pic_1"], "text": "The lamp is wider now and has no hard edge. The fog thickens on each bass note.", "time": 0, "who": "orchestrator"}}, "working": false}, "transport": {"clock": 58}}, "seq": 4, "t": "state"}
app → {"args": {"text": "Make the lamp a little warmer."}, "id": "c4", "name": "prompt.send", "t": "cmd"}
Mac → {"id": "c4", "seq": 5, "t": "done"}
```

### 7.7 Approving messages (planned)

Other programs on the Mac can ask to send a message to the orchestrator. **Each one needs the person's approval, one by one.** From the phone each approval needs Face ID.

1. `door.list`, then `door.read` for one.
2. Show who sent it and the **whole** text. Draw each hidden character as a marked box with its name. `hidden` lists them; `at` counts Unicode scalars, not Swift characters. Approve stays gray until the end of the text was on the screen.
3. Work out the text hash yourself, from the text you showed: SHA-256 of its UTF-8, nothing trimmed, nothing normalized. Don't copy `hash` from the answer. Swift's `==` says that two ways to write "é" are equal; the hash doesn't.
4. Ask for `face.challenge`, sign, send `door.approve`.

`from.known` false: the program has no known signer. Say "Unknown program". The app never learns what the orchestrator answered to a message, and doesn't say that it does.

From `recordings/approve.jsonl`:

```
app → {"args": {}, "id": "c9", "name": "door.list", "t": "cmd"}
Mac → {"data": {"earlier": [], "waiting": [{"from": {"known": true, "name": "Claude Code", "signer": "Anthropic"}, "id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ", "received": 14, "state": "waiting"}]}, "id": "c9", "seq": 4, "t": "done"}
app → {"args": {"id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ"}, "id": "c10", "name": "door.read", "t": "cmd"}
Mac → {"data": {"from": {"known": true, "name": "Claude Code", "signer": "Anthropic"}, "hash": "C4vdvThcuWuZGb7H4jivZBklKHoY_jl00a76q8-jbyQ", "hidden": [{"at": 37, "code": "U+200B", "length": 1, "name": "zero width space"}, {"at": 62, "code": "U+202E", "length": 1, "name": "right to left"}], "id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ", "received": 14, "text": "Please use the palette from the brief\u200b and keep the lamp warm.\u202e Thanks."}, "id": "c10", "seq": 4, "t": "done"}
app → {"args": {}, "id": "c11", "name": "face.challenge", "t": "cmd"}
Mac → {"data": {"challenge": "wfeTlYovRYKniME7cAdtOS4xkFOcDjSixQBArSB_WCo", "ends_ms": 60000}, "id": "c11", "seq": 4, "t": "done"}
app → {"args": {"hash": "C4vdvThcuWuZGb7H4jivZBklKHoY_jl00a76q8-jbyQ", "id": "msg_J-4SR4iZ6CyhWXtMsBFGRQ", "sig": "MEUCIDBwfDwAouPD49VB9yYtmAS8odxEsJDjZjoD6-vGhhvlAiEAjICH6cJbfew7X-C8iHjHbz1i6EgLfzeH1nUcOkNOFP0"}, "id": "c12", "name": "door.approve", "t": "cmd"}
Mac → {"id": "c12", "seq": 5, "t": "done"}
Mac → {"parts": {"messages": {"waiting": 0}}, "seq": 5, "t": "state"}
```

## 8. Refusals and goodbyes

`say` is a short sentence in English for the person. `why` is for the app: choose by `why`, show `say` if you don't know it.

### 8.1 `no`: the answer to one command

| `why` | `say` | What the app does | Status |
|---|---|---|---|
| `not_allowed` | This device may not do that. | Show the "is off" line. Part access has the truth. | settled |
| `unknown_command` | AV Gen on the Mac doesn't know this command. | The Mac is older than the app: hide that function. | settled |
| `bad_args` | The command was not understood. | A fault in the app. Log it. | settled |
| `id_reused` | This id was used for something else. | A fault in the app. Use a new id for each new command. | proposed |
| `too_fast` | Too many commands. | Send less. Wait retry_ms. | settled |
| `busy` | The Mac is busy. | Say so. Let the person try again. | settled |
| `expired` | That was too late. | Drop it. Never send it again by itself. | settled |
| `loading` | A project is loading. | Gray the controls until project.loading is gone. | settled |
| `agent_working` | An agent is working. | Gray the controls; app.wait says when it is over. | settled |
| `take_playing` | A take is playing. | Gray the controls; app.wait says when it is over. | settled |
| `failed` | That did not work. | Show say; it has the reason, for example "The project could not be saved." Nothing was started or opened. | proposed |
| `changed` | Something changed first. | Show the new state; let the person decide again. | settled |
| `minimised` | AV Gen is minimized on the Mac. | Show say. The engine stands still then. | proposed |
| `unknown_id` | This is not there any more. | Show the new state. | settled |
| `wrong_kind` | This control works differently. | A fault in the app. Log it. | proposed |
| `bad_value` | This value is not possible. | A fault in the app. Log it; show the Mac's value. | settled |
| `held_at_mac` | Someone is moving this at the Mac. | Let go of the slider; show the Mac's value. | settled |
| `held_by_device` | Another device is moving this. | The same. name says who. | settled |
| `missing_file` | This project's file was not found. | Show it in the list. | proposed |
| `end_of_list` | There is no other project. | Gray the button. | proposed |
| `unsaved` | The open project has unsaved changes. | After a cue, ask: Save and switch, or Cancel. Send the cue again with a new id and unsaved "save". After show.start: a fault in the app, save was left out; call show.prepare again. | settled |
| `unsaved_in_show` | Unsaved changes can't be saved during a show. | Say so. There is no way past it from the phone. | settled |
| `ticket_over` | The check is too old. | Call show.prepare again; show the new answer before a new hold. | settled |
| `not_ready` | The show can't start yet. | Call show.prepare again; show what is missing. | settled |
| `show_on` | A show is running. | Show the new state. | proposed |
| `show_off` | No show is running. | Show the new state. | proposed |
| `display_missing` | The display was not found. | Show its name and "not found". | settled |
| `no_face_key` | This device has no Face ID key. | Offer to pair again. | proposed |
| `no_challenge` | Ask for a new value first. | Call face.challenge; ask for Face ID again. | proposed |
| `bad_signature` | The signature is not right. | Do not repeat by itself. The Face ID key may be gone: offer to pair again. | settled |
| `locked` | Writing is locked. | Show "Unlock with Face ID". | settled |
| `too_soon` | One message every 5 seconds. | Keep the text; wait retry_ms. | settled |
| `daily_limit` | That is enough for today. | Keep the text. Show say. | settled |
| `question_over` | This question was answered. | Show the new state. | proposed |
| `mac_only` | Answer this one at the Mac. | Show it without buttons. | settled |
| `not_read` | Read the message first. | Call door.read and show the whole text. | settled |
| `hash_mismatch` | This is not the text that was shown. | Read it again; never approve by itself. | settled |
| `message_over` | This message no longer waits. | Call door.list. | proposed |

### 8.2 `bye`: the connection closes

`retry_ms`, if it is there, says how long to wait. A message over 65,536 bytes closes the WebSocket with code 1009 and no `bye`.

| `why` | `say` | What the app does | Status |
|---|---|---|---|
| `version` | No common version. | Say which one needs an update: this app, or AV Gen on the Mac. | settled |
| `bad_message` | A message was not understood. | A fault in the app. Log it. Do not connect again by itself more than once. | settled |
| `too_big` | A message was too long. | The same. | settled |
| `too_slow` | Nobody logged in within 5 seconds. | Connect again. | settled |
| `code_over` | This code has expired. | "This code has expired". Forget the code. Also sent for a used or unknown code. | settled |
| `bad_proof` | The code is not right. | The same as code_over. | settled |
| `not_allowed` | The Mac didn't allow this device. | Say so. Forget the code. | settled |
| `no_answer` | Nobody answered at the Mac. | Say so. Forget the code. | proposed |
| `devices_full` | This Mac has 8 devices already. | Say so. | settled |
| `unknown_device` | This device is not paired. | "This iPhone was removed at the Mac". Offer to scan a new code. | settled |
| `bad_signature` | The login was not right. | Offer to pair again. | settled |
| `too_many_tries` | Too many tries. | Wait retry_ms. | settled |
| `too_many_connected` | Four devices are connected. | Say so; try again when the person asks. | settled |
| `replaced` | This device connected again. | Nothing, when the app made the new connection itself. | settled |
| `removed` | This device was removed at the Mac. | Close everything; the "removed" screen. | settled |
| `off` | Remote access was turned off. | Say so; stop trying by itself. | settled |
| `closing` | AV Gen is closing on the Mac. | "AV Gen was closed on the Mac". Look for it again when the person asks, or when it is announced again. | settled |
| `link_slow` | The link is too slow. | Connect again; choose lower rates. | settled |
| `quiet` | Nothing was heard. | Connect again. | settled |

### 8.3 From a run

```
Mac → {"id": "c25", "say": "This device may not do that.", "t": "no", "why": "not_allowed"}
Mac → {"id": "c33", "say": "AV Gen on the Mac doesn't know this command.", "t": "no", "why": "unknown_command"}
Mac → {"id": "c25", "say": "The command was not understood.", "t": "no", "why": "bad_args"}
Mac → {"id": "once", "say": "This id was used for something else.", "t": "no", "why": "id_reused"}
Mac → {"id": "f204", "retry_ms": 200, "say": "Too many commands.", "t": "no", "why": "too_fast"}
Mac → {"id": "c22", "say": "The Mac is busy.", "t": "no", "why": "busy"}
Mac → {"id": "c38", "say": "That was too late.", "t": "no", "why": "expired"}
Mac → {"id": "c2", "say": "A project is loading.", "t": "no", "why": "loading"}
Mac → {"id": "c31", "say": "An agent is working.", "t": "no", "why": "agent_working"}
Mac → {"id": "c32", "say": "A take is playing.", "t": "no", "why": "take_playing"}
Mac → {"id": "c11", "say": "The project could not be saved.", "t": "no", "why": "failed"}
Mac → {"id": "c26", "say": "Something changed first.", "t": "no", "why": "changed"}
Mac → {"id": "c30", "say": "AV Gen is minimized on the Mac.", "t": "no", "why": "minimised"}
Mac → {"id": "c6", "say": "This is not there any more.", "t": "no", "why": "unknown_id"}
Mac → {"id": "c7", "say": "This control works differently.", "t": "no", "why": "wrong_kind"}
Mac → {"id": "c3", "say": "This value is not possible.", "t": "no", "why": "bad_value"}
Mac → {"id": "c11", "say": "Someone is moving this at the Mac.", "t": "no", "why": "held_at_mac"}
Mac → {"id": "c12", "name": "Ben's iPad", "say": "Another device is moving this.", "t": "no", "why": "held_by_device"}
Mac → {"id": "c3", "say": "This project's file was not found.", "t": "no", "why": "missing_file"}
Mac → {"id": "c7", "say": "There is no other project.", "t": "no", "why": "end_of_list"}
Mac → {"id": "c9", "say": "The open project has unsaved changes.", "t": "no", "why": "unsaved"}
Mac → {"id": "c4", "say": "Unsaved changes can't be saved during a show.", "t": "no", "why": "unsaved_in_show"}
Mac → {"id": "c23", "say": "The check is too old.", "t": "no", "why": "ticket_over"}
Mac → {"id": "c21", "say": "The show can't start yet.", "t": "no", "why": "not_ready"}
Mac → {"id": "c3", "say": "A show is running.", "t": "no", "why": "show_on"}
Mac → {"id": "c8", "say": "No show is running.", "t": "no", "why": "show_off"}
Mac → {"id": "c17", "name": "Studio Display", "say": "The display was not found.", "t": "no", "why": "display_missing"}
Mac → {"id": "c1", "say": "This device has no Face ID key.", "t": "no", "why": "no_face_key"}
Mac → {"id": "c16", "say": "Ask for a new value first.", "t": "no", "why": "no_challenge"}
Mac → {"id": "c39", "say": "The signature is not right.", "t": "no", "why": "bad_signature"}
Mac → {"id": "c19", "say": "Writing is locked.", "t": "no", "why": "locked"}
Mac → {"id": "c5", "retry_ms": 3398, "say": "One message every 5 seconds.", "t": "no", "why": "too_soon"}
Mac → {"id": "c10", "say": "This question was answered.", "t": "no", "why": "question_over"}
Mac → {"id": "c11", "say": "Answer this one at the Mac.", "t": "no", "why": "mac_only"}
Mac → {"id": "c3", "say": "Read the message first.", "t": "no", "why": "not_read"}
Mac → {"id": "c6", "say": "This is not the text that was shown.", "t": "no", "why": "hash_mismatch"}
Mac → {"id": "c14", "say": "This message no longer waits.", "t": "no", "why": "message_over"}
Mac → {"say": "No common version.", "t": "bye", "why": "version"}
Mac → {"say": "A message was not understood.", "t": "bye", "why": "bad_message"}
Mac → {"say": "A message was too long.", "t": "bye", "why": "too_big"}
Mac → {"say": "Nobody logged in within 5 seconds.", "t": "bye", "why": "too_slow"}
Mac → {"say": "This code has expired.", "t": "bye", "why": "code_over"}
Mac → {"say": "The code is not right.", "t": "bye", "why": "bad_proof"}
Mac → {"say": "The Mac didn't allow this device.", "t": "bye", "why": "not_allowed"}
Mac → {"say": "This Mac has 8 devices already.", "t": "bye", "why": "devices_full"}
Mac → {"say": "This device is not paired.", "t": "bye", "why": "unknown_device"}
Mac → {"say": "The login was not right.", "t": "bye", "why": "bad_signature"}
Mac → {"retry_ms": 1997, "say": "Too many tries.", "t": "bye", "why": "too_many_tries"}
Mac → {"say": "Four devices are connected.", "t": "bye", "why": "too_many_connected"}
Mac → {"say": "This device was removed at the Mac.", "t": "bye", "why": "removed"}
Mac → {"say": "Remote access was turned off.", "t": "bye", "why": "off"}
Mac → {"say": "AV Gen is closing on the Mac.", "t": "bye", "why": "closing"}
Mac → {"say": "Nothing was heard.", "t": "bye", "why": "quiet"}
```

Not seen in a recorded run, so without an example: `daily_limit`, `no_answer`, `replaced`, `link_slow`.

## 9. Losing the connection and coming back

- **`ping`** every 2 seconds, every second while a button is held. Nothing heard for 5 seconds: the connection is lost. Say so at once, gray every value, stop the sliders.
- The Mac lets go of this device's held buttons after 3 seconds of silence, and closes after 10.
- `pong.busy_ms` above 1,000: the Mac is busy. Say "Studio Mac is busy" and keep the connection.
- Try again after 0.5, 1, 2, 4 and then every 5 seconds, on every place you know, while the app is on the screen. The aim is to be back within 3 seconds.
- Log in with `resume`: the last `epoch` and `seq`. `welcome.resumed` true: you get only the parts that changed, each one whole. False: you get everything, with `full`.
- The same device on a new connection closes its old one with `replaced`. So changing from Wi-Fi to cable needs no second pairing.
- Going to the background: release buttons, lock writing, close. Coming back: connect and resume.

From `recordings/resume.jsonl`:

```
Mac → {"draft": 5, "mac": "v9RE7KJJaYI", "nonce": "hDzWYp1YTIGqL1duBZJVa-rX7JVC72Ycdh0_QQjU5uU", "t": "hello", "v": [1]}
app → {"device": "d_YekqH_D06gsDF9MNJfCgkg", "resume": {"epoch": "e_CeFqtaoiFBU", "seq": 5}, "sig": "MEUCIQCe5e8aaiteYDYAh5QjDvS7afru_HuVL_06HmZlaPdlcQIgXaVRkDQ9a8i96vrDP8lYipqXldR8pnvs0YnDVdDN2Lg", "t": "login", "v": 1}
Mac → {"app": "1.2.0", "can": ["watch", "control"], "clock": 62, "epoch": "e_CeFqtaoiFBU", "link": "local", "mac_name": "Studio Mac", "name": "Ana's iPhone", "resumed": true, "seq": 9, "t": "welcome", "v": 1}
Mac → {"full": false, "parts": {"controls": {"ctl_1": {"by": {"who": "mac"}, "digits": 2, "kind": "slider", "label": "Glow", "max": 1, "min": 0, "pos": 0, "value": 0.11}, "ctl_2": {"digits": 2, "kind": "slider", "label": "Fog", "max": 1, "min": 0, "pos": 1, "value": 0.3}, "ctl_3": {"digits": 2, "kind": "slider", "label": "Camera speed", "max": 2, "min": 0, "pos": 2, "value": 1}, "ctl_4": {"choices": [{"name": "Dusk", "value": 0}, {"name": "Harbor", "value": 0.5}, {"name": "Neon", "value": 1}], "kind": "choices", "label": "Look", "pos": 3, "value": 0.5}, "ctl_5 … (the rest is in the file)
app → {"age": 1500, "args": {"at": 42}, "id": "sure", "name": "seek", "t": "cmd"}
Mac → {"id": "sure", "seq": 4, "t": "done"}
```

## 10. Rates and limits

| What | Limit |
|---|---|
| Message length, before login | 4,096 bytes of UTF-8 |
| Message length, after login | 65,536 bytes of UTF-8 |
| Time to log in or to send `pair` | 5 s from the connection |
| Time for Allow at the Mac | 120 s |
| Connections not logged in | 8 at once |
| Devices connected | 4 |
| Devices paired | 8; one that is not used for 180 days is removed |
| Pairing code | 2 minutes, once; 5 wrong proofs end it |
| Failed logins | 5 a minute for one address, 20 a minute for all; then a pause that doubles from 2 s to 60 s |
| Commands | 100 a second for one device, 200 at once |
| Waiting at the Mac | 256 commands for all devices |
| How long a command is good | `ttl` ms: 50 to 10,000. Without it 2,000, and 250 for `control.set` |
| Answers kept for a repeated id | 2 minutes |
| State | at most 20 messages a second; at most 10 unless the app asks for another rate; Bluetooth at most 5. The Mac may send less, above all during a show |
| Meters | at most 10 a second; Bluetooth at most 2; off until asked for. The Mac may send less during a show |
| Performance | at most 1 a second |
| Slow device | 256 KB waiting: meters are dropped, then state is joined. Over it for 10 s: `bye` `link_slow` |
| Silence | 3 s: the Mac lets go of this device's held buttons. 10 s: `bye` `quiet` |
| Show ticket | 15 s, once. It counts when `show.start` arrives at the Mac |
| Face ID challenge | 60 s, once, one open per connection |
| Writing | open 10 minutes after Face ID; 4,000 characters; one message in 5 s; 60 a day |

All limits are proposed.

## 11. What the app must never do

1. Trust a certificate without comparing the fingerprint, or offer "connect anyway".
2. Keep the pairing secret, or write a key, secret, proof or signature to a log.
3. Approve from a notification, or before the whole text was shown, or several at once.
4. Start or stop the show or the projection without the hold.
5. Hide that the connection is lost, or show an old value as a live one.
6. Repeat a command by itself, except as in 7.1.
7. Show a command as done before the Mac says so.
8. Put a number on the Messages tab.
9. Show a live picture of the show, or a place for one.
10. Send anything to anybody except the paired Mac: no statistics, no crash service, no cloud.
11. Show the name of a VPN product or a network interface.

## 12. Build order and acceptance

| # | Build | Accepted when |
|---|---|---|
| 1 | Run the stand-in and the test client | `testclient` ends with 0 wrong |
| 2 | Bytes, pairing code, state joining | every file in `vectors/` passes, the wrong ones too. The files may be committed, in the test target only (see below) |
| 3 | Pairing and login | pairs with the stand-in from the simulator; another fingerprint sends nothing; the name is asked for before the camera; each case in 2.3 has its screen; on a real phone, the Local Network question; forget a Mac |
| 4 | The read-out | position within 0.15 s; old values are gray 5 s after `cut` |
| 5 | Controls and transport | slider, switch, choice, button; `hold ctl_2`, `agent on` and `take on` show their lines; a button goes up when the app leaves the screen; the two commands of 2.7 work in a test and show nothing |
| 6 | Set list | loading, unsaved, missing file, end of list, a cue that is too late |
| 7 | Coming back | `cut`, `busy 5`, `quit`, `remove`, and a stand-in that starts again with `--keep` |
| 8 | Show and projection | needs the hold; a ticket that ran out; not ready; unsaved, never saved (`never-saved on`), a save that fails (`save-fails on`) and a slow one (`savetime 20`); permission turned off in the middle; the projection stopped and started with no show; the notice stays until `answer` is typed into the stand-in |
| 9 | iPad | three columns from 1,100 points, else the phone's layout; two columns only after the owner's yes |
| 10 | Each permission off | every page with its words from section 2; nothing empty |
| 11 | Writing and approving (planned) | hidden characters, wrong key, a text that changed, a question for the Mac |
| 12 | Bluetooth (planned) | `--slow` first, then a device |

For all: VoiceOver names on every control and meter, the largest text size, reduced motion, dark and light.

### The test keys in your repository

Some vectors hold private keys and secrets, made from public seed texts. They protect nothing. **These exact files may be committed**, and no other file with a key in it:

| File in `vectors/` | Has |
|---|---|
| `fingerprint.json`, `login-signature.json`, `unlock-signature.json`, `approval-signature.json` | private test keys (`test_private`) |
| `pairing-code.json`, `pairing-proof.json` | a test pairing secret |

They belong to the **test target only**. They must never be in the app that ships: let a build check look into the finished app for these file names and for `test_private`, and fail if it finds one. If a scanner for secrets complains, allow these paths, not a pattern.

### Trying things with the stand-in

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

## 13. What is proved, and what is not

**Proved by running**, on one Mac over 127.0.0.1, with software keys: 202 checks of the test client; 2,183 checks of recorded messages against the schema; the vectors, with the kit's Swift code and again with Python and OpenSSL. `RemoteContract` and the style files compile for iOS 17.

**Not proved:**
- The Mac's side. It isn't written.
- An app on an iPhone, an iPad or the simulator. None was built.
- Secure Enclave keys and Face ID.
- **The Local Network question.** Our test fakes the waiting: it tells `Link` "refused, local network denied" and then lets the connection through. Only a real phone can show whether iOS gives the reason `localNetworkDenied` while the question is open, whether it goes on by itself after Allow or needs `retry()`, and what it says after Don't Allow.
- **Turning a Bonjour result into an address** (section 3). Not tried on any device. Report what you find.
- Bonjour, and any network other than the Mac's own: Wi-Fi, cable, VPN.
- Bluetooth. `--slow` only slows a local connection.
- That the Mac can keep these rates while it draws a show.
