# Problems found in the remote kit

K1 to K15 were found in edition 2 and are **answered in edition 4** (its `CHANGES.md` has each number). New problems start at K16 and name the edition they were found in.

Reported as handoff section 0 asks. "Blocks" is the step of handoff section 12 that can't be finished without an answer.

## Need an answer

| # | Where | Problem | Recommendation | Blocks |
|---|---|---|---|---|
| K1 | §7.5, §2; `screens/2`, `5`, `8` | Stopping the show leaves the projection open, and `projection.start` works without a show. But with no show running, the Show card draws only "Start show…". So after a show is stopped, the phone can't close the projection. | When no show runs, draw the same Projection row and hold button as in "The show is on", above "Start show…". | 8 |
| K2 | §4.4, §5.1 (`pair.name`) | The examples send "Ana's iPhone". Since iOS 16 an app gets only "iPhone" from `UIDevice.name`, unless Apple grants an entitlement. With two phones, the Mac's list and "… is moving this" can't tell them apart. No screen lets the person type a name. | Add one name field before pairing, filled with "iPhone" or "iPad". Don't rely on the entitlement: Apple has to approve it. | 3 |
| K3 | §4.6, §8.2, §12 step 3 ("each case has its screen") | Not drawn: `no_answer`, `devices_full`, `too_many_connected`, `too_many_tries`, `off`, `version`, `bad_signature`. | Use the layout of the drawn failure screens (mark, title, one button) with the words of §8.2. | 3 |
| K4 | §3 | Not drawn: Local Network refused, camera refused. §3 asks for words and a link to Settings. | Same layout, button "Open Settings". For the camera keep "Paste the code". | 3 |
| K5 | `screens/1`, `2` | No drawn way from a connected Mac to the list of Macs: "Other Macs" is only on "closed" and "removed". No way to forget a Mac either. | Tapping the Mac's name in the header opens the list. Swipe to forget, with a question first; it says that the Mac keeps the pairing until it is removed there. | 3 |
| K6 | §7.2 (`scene_state.go`, `preset.recall`), §1 | Both are first-version commands, and §1 says Control includes states and presets. No screen draws them. | Leave them out of the screens until drawn; build and test them in the protocol layer. | 5 |
| K7 | §7.5 (`show.mac_asks`) | The words must be shown. No screen draws them. | Use the Notice part from `STYLE.md`: the Mac's words, then "Answer at the Mac". | 8 |
| K8 | `screens/`, all | iPad portrait, narrow iPad windows and iPhone landscape aren't drawn. iPadOS 26 and later ignores the full-screen key, so the iPad app is resizable whatever we choose. | iPad: three columns when wide, two when medium, the phone's layout when narrow. iPhone: portrait only. | 9 |
| K9 | `brand/USE.md` (fonts) | The font licenses must be in the app's credits. No screen draws credits. | Put them in the app's page of the Settings app (a Settings bundle); no new screen. | release |

## Contradictions: a default is proposed

| # | Where | Problem | Proposed |
|---|---|---|---|
| K10 | `STYLE.md` "Icons" and `screens/` | The table and the approved screens show different marks for Show, Set list, Orchestrator, Messages, and for pause and stop (filled or outlined). | Follow the screens, with the nearest SF Symbol. |
| K11 | `STYLE.md` "Slider" and `screens/3`, `8` | "Moved at the Mac", "Moved by Ben's iPad" against "Held at the Mac", "Studio iPad is moving this". | Follow the screens. |
| K12 | §2 and `screens/5` | "One line" where to turn a permission on, against a longer text. | Follow the screens. |

## Technical notes

| # | Where | Problem | What we do |
|---|---|---|---|
| K13 | §3; `RemoteContract/Link.swift` | `Link` ends the connection as soon as it is `.waiting`. Apple's TN3179 says a connection may be refused before the person has answered the Local Network alert, that it then waits, and that the system tries again once access is given. So with `Link` as it is, a first pairing on a real phone can fail while the alert is still open. The simulator doesn't show this. | §3 says the file *may* be used, so we don't have to. Our own connection type follows the same rules of §3 and §4, and handles `.waiting`. See ADR 0003. **Exactly how it fails: `docs/k13-link-waiting.md`.** |
| K14 | `vectors/*-signature.json`, `fingerprint.json` | They hold private keys, marked `test_private`, made from public seed texts. The project's rule is that no private key is committed. | Needs a yes or no: the vectors are required by §12 step 2 and can't run in CI unless they are in the repository. They protect nothing. |
| K15 | §3 (Bonjour) | Turning a Bonjour result into an address is marked "not proved". | Prove it on a device in step 3, and report. |

## The owner's answers, 1 January 2027

Edition 4 has arrived and was compared with these, one by one. The two points where it says something different are under "Edition 4 against the answers", with the owner's decision.

| # | Answer |
|---|---|
| K1 | Yes. The projection row is visible whenever this phone has the show permission; its button is gray when it can't be used. Hold 1 second to start, 2 seconds to stop. |
| K2 | Yes. The name is filled in with "iPhone" or "iPad", so one tap accepts it. |
| K3, K4 | Yes, the approved layout. One plain sentence and one useful button on each. |
| K5 | Yes. Ask before forgetting a Mac, and say that the phone must also be removed at the Mac. |
| K6 | Build the commands. **The drawing is approved** (`docs/drawings/k6-states-and-presets-*.png`): two cards below the controls. |
| K7 | Yes. Say that the question is answered at the Mac. The notice stays until it has been answered. |
| K8 | Yes. iPhone portrait only. **The two-column layout is approved** (`docs/drawings/k8-ipad-two-columns-*.png`), from 700 to 1,100 points. |
| K9 | Yes, the font licenses go on the app's page in the Settings app. |
| K10, K11, K12 | Follow the approved screens. |
| K13 | Our own connection code stays, if it passes all the kit's checks and test files. `Link.swift` is being fixed in the kit. |
| K14 | Yes, only for the kit's own test files, and only in the test target. Never in the shipped app. A secret scan allows those exact files, not private keys in general. |
| K15 | Prove it on a real device in step 3 and report the result. **Proved on the iPhone 11, 1 January 2027:** the way in §3 works (`testing-strategy.md`). |

Also agreed: iOS and iPadOS 26 as the oldest version; no third-party code in the app.

## New problems (K16 and on)

| # | Edition | Where | Problem | What we do |
|---|---|---|---|---|
| K16 | 3 | §12 step 2; `MakeVectors/main.swift` | "Every file in `vectors/` passes", but `make-vectors --check` skips `messages.json` (63 messages, right and wrong). "53 right, 0 wrong" says nothing about it. §13 speaks of a check against the schema, but the kit has no program for it. | Our tests check all 63 against the schema. |
| K17 | 4 | `screens/2` ("minimised"), `brand/USE.md`, `style/STYLE.md`, `say` of `minimised` in §8.1, sample names ("Night Harbour") | The owner wants American spelling everywhere. The kit is British: minimised, colour, grey, licence, normalised, Harbour. | The app's own words are American ("AV Gen is minimized on the Mac"). Where the kit's texts are shown as they come, such as an unknown `say`, they stay as sent. **The protocol's values must not change** (`why: "minimised"`, `window: "minimised"`). |
| K18 | 4 | `brand/USE.md`, `CHANGES.md` edition 2 | "Use it wherever the app names itself. Add nothing to it", but the owner registered the App Store name **AV Gen Remote**. | The store's name is AV Gen Remote; everywhere in the app and under the icon it is AV Gen. |
| K19 | 4 | §5.2 (`welcome.link`), `screens/2` | `link` can be `local` (the app and AV Gen on the same Mac), which has no word and no mark. Only the stand-in and the simulator give it. | "Local" with the Mac's mark. Nobody sees it on a real phone. |
| K20 | 4 | §2.3, "Paste the code" | iOS asks "Allow Paste?" before the app may read a code copied in another app. If the person says no, the app gets nothing, and the table has no row for that. An empty clipboard looks the same. | **Decided by the owner, 1 January 2027:** "AV Gen couldn't read the code", with "Scan again". |
| K21 | 4 | `style/AVGenColors.swift` | The app crashed when a color was drawn off the main thread: the file's closure belongs to the main actor if the project has "Default Actor Isolation: MainActor", as new Xcode projects do. | We turned that setting off. The kit's file is unchanged. The kit should say so, or mark the closure `@Sendable`. |
| K22 | 4 | §3, §5.2 (`link`), `screens/2` ("The four connections"), `STYLE.md` "Icons" | The kit plans VPN as a fourth connection. **The owner, 1 January 2027: the app won't support VPN.** | Left out of the app and the plan. If a Mac still sends `link: "vpn"`, the login goes on and the header says "Connected". The next edition of the kit should drop it. |
| K23 | 4 | `brand/USE.md`, `ios-icon/` | The approved phone icon has waves over the letters, which look like a Wi-Fi sign. **The owner, 1 January 2027: AV with the colored bars under it.** | Made from the layers of the Mac app's icon, on the phone icon's backgrounds (`App/IconSource/make-icon.swift`). The next edition of the kit should have it. |
| K24 | 4 | §12 step 1; `TestClient/Phone.swift`, `connect` | It forgets the old connection's end before it has made the new one. An end that comes in between counts for the new one, so a check says "got nothing" or the checks after it fail. Seen once in CI, and made to happen by widening the gap by 50 ms. | `Tools/KitChecks` silences an old connection as soon as there is a new one. The kit's file is unchanged and should be fixed. |
| K25 | 4 | §12 step 1; `StandIn/Session.swift`, `busy_ms` | "the Mac still answers ping while it is busy" fails now and then, also with the kit's own client and `Link` (1 of 6 runs): a ping within half a millisecond gets `busy_ms` 0, and the check wants more than 0. | Nothing. A run that fails on this line alone is run again. |
| K26 | 4 | §2.3, "The Mac can't be reached while pairing", "Turned off", "Too many connected", "Login not accepted" | With a Mac that is already paired these screens have no way to the list of Macs (§2.4). If that Mac is gone for good, the person meets the same screen at every start. Found on the iPhone, 1 January 2027. | **Decided by the owner, 1 January 2027:** every failure screen of a paired Mac has "Other Macs" under the button, as drawn on "Removed" and "AV Gen closed". While pairing for the first time it isn't there. The next edition of the kit should say so. |
| K27 | 4 | `screens/1` ("No Mac yet"), `brand/USE.md` ("use the file as it is") | The first page is drawn with the whole logo. **The owner, 1 January 2027: only the letters there, without the bars.** | The bars still dance when the app opens, then they sink away. The kit's file is unchanged: the bars are masked. The next edition of the kit should have it. |
| K28 | 4 | §3, "The Local Network question" | If Local Network was refused earlier, iOS asks nothing and refuses at once. Pairing with a new Mac then shows "Connecting" for up to 60 seconds, because the app never stops being active and so `retry()` is never called. | **Decided by the owner, 1 January 2027:** if the app has stayed active for 5 seconds after the refusal, no question is on the screen, so "AV Gen may not use the local network" is shown then. A question is never hurried: while it is there, the app isn't active. With a known Mac it is 5 seconds already, as §3 says. |
| K29 | 4 | `screens/2`, §6.3 (`performance`) | "0 dropped" and "99% even" are green on the drawing. Nothing says at which values they stop being green, or what color comes then. | **Decided by the owner, 1 January 2027:** dropped is amber (`warning`) from 1, even is amber below 95%; otherwise green. The percent is cut, not rounded, so that 94.9 doesn't read as an amber 95. |
| K30 | 4 | `screens/2`, §5.2 (`meters`) | "Left" and "Right" are drawn, but `channels` may have another count. | **Decided by the owner, 1 January 2027:** "Channel 1", "Channel 2" and so on, if there aren't exactly two. |
| K31 | 4 | §6.3 (`project.load_error`), `screens/4` | A project that fails to open isn't drawn, and the stand-in never sends it. | **Decided by the owner, 1 January 2027:** the Notice part on the Set list page: "Tidal didn't open." and the Mac's own sentence. Tested only in the core, with a made-up message. |
| K32 | 4 | §6.3 (`set_list.items[].first_time`) | What it means and what the app shows for it isn't said. | It is ignored. |
| K33 | 5 | §7.5 (`show.prepare`, `checks[].what`), `screens/5` | `microphone` and `window` are in the table, but they aren't drawn and the stand-in never sends them. A `what` the app doesn't know has no words at all. | The rows are called "Microphone" and "Window". An unknown one shows its own `name`, or "Also", with the Mac's words and mark, so that a blocker is never hidden. |
| K34 | 5 | `screens/8`, §2.6; `docs/drawings/k8-*` | The speed tiles are drawn under "Now". On an 11-inch iPad they were partly behind the transport, while the middle column was empty. | **The owner, 1 January 2027: use the middle column, so that nothing is under the transport.** The tiles stand under the controls. If they don't fit there, as in a project with many controls, they stand under the set list. The columns end above the transport. Approved by the owner on the iPad. The next edition of the kit should have it. |
| K35 | 5 | §2 (the two planned pages), §12 steps 10 and 11 | Until writing and approving are built, their pages say `"…" is off`. If the permission is **on** at the Mac, that is wrong, and no words are given. | **Decided by the owner, 1 January 2027:** "Not in this version yet", and under it "Write to the orchestrator at the Mac." or "Approve messages at the Mac." **Gone with step 11.** |
| K36 | 5 | §2, §2.1, §7.5 steps 3 and 6, §11 number 4; `STYLE.md` ("Hold button"); `screens/2`, `5`, `8` | The projection and the show start and stop by holding 1 or 2 seconds, and never without it. The owner tried it on both devices. | **Decided by the owner, 1 January 2027: ordinary buttons, a tap is enough.** "Start projection", "Stop projection", "Start" in the sheet, "Stop show". No question follows, for VoiceOver neither. This replaces the hold times in K1. The protocol doesn't change, because the Mac can't see a hold. The buttons of a project that are down while a finger is on them (`control.press`) stay as they are. The next edition of the kit should have it. |
| K37 | 5 | `screens/`, "Reconnecting" ("Last seen 9 s ago") | The space lets the "s" fall onto the next line, and a long outage reads "95 s". Found by the owner on the iPad. | **Decided by the owner, 1 January 2027:** "17s" without the space, and from 60 seconds on "1m 5s", later "1h 2m", never broken over two lines. The next edition of the kit should have it. |
| K38 | 5 | §4.2, §7.6, §7.7, §8.1 (`no_face_key`, `bad_signature`); `screens/6`, `7` | Writing and approving need the Face ID key. (a) Devices with Touch ID, such as the owner's iPad (10th generation), have no Face ID, so neither works there; whether Touch ID may take its place isn't said. (b) "Offer to pair again" has no screen and no words. (c) Nor has Face ID that is locked after too many tries, or that AV Gen may not use. | (a) **Owner: yes, Touch ID may take its place** (2 January 2027, passed on by the Mac app's session): the same kind of key, tied to the fingers enrolled now, no passcode instead, and the words say "Touch ID". **(b) and (c) wait for the owner.** Our words until then, with "Touch ID" where the device has that: "Face ID isn't available", "AV Gen can't use Face ID on this iPhone. Write to the orchestrator at the Mac." (or "Approve at the Mac."); "Pair this iPhone again", "Face ID has changed, or wasn't used when this iPhone was paired. Until you pair it again, writing and approving don't work. Everything else does.", with "Scan a new code"; "Face ID is locked. Lock this device, unlock it with the passcode, and try again." Decline and block work without Face ID. |
| K39 | 5 | §2 (Orchestrator: "working"), §7.2 (`prompt.stop`) | The state "working" and the command that stops the orchestrator aren't drawn. | **Owner: yes** (2 January 2027, passed on by the Mac app's session). A line under the last entry: a spinner, "Working", and a button "Stop". |
| K40 | 5 | §5.4, §6.3 (`conversation`); `screens/6` | Not drawn: entries of `agent` and `program`, an entry that was cut, the small pictures of a result, a question that takes words (`words`), a text that is too long. | **Owner: yes** (2 January 2027, passed on by the Mac app's session). The name that was sent, else "Agent" or "Program"; "The rest is at the Mac."; no pictures, §5.4 is planned; what stands in the field answers the question; "At most 4,000 characters. This has 4,012." |
| K41 | 5 | §7.2 (`door.list`), `screens/7` | `sent` has no words. The order of `earlier` isn't said. On the phone it isn't drawn where "Earlier" stands while a message waits; on the iPad it is. | **Owner: yes** (2 January 2027, passed on by the Mac app's session). "Approved, sent"; the newest first; on the phone "Earlier" is there only when nothing waits. |
| K42 | 5 | §6.3 (`messages.waiting`) | The Mac says only how many wait. If one goes at the same moment as another comes, the number is the same and no `state` is sent, so the page keeps the old one. | The app looks anew whenever `messages` is mentioned. Approving the old one is refused (`message_over`), and then the list is right. The kit could send a number that always grows. |
| K43 | 5 | §7.7; `RemoteContract/HiddenCharacters.swift` | The kit's function doesn't find U+2800 (looks like a space), U+1D159 and U+16FE4 (no width). They hide no words, but they can't be seen. | The app marks these three as well. The function in the kit should have them, or the Mac and the phone mark different ones. |
| K44 | 5 | §4.2, §4.4 | Pairing again with a Mac that the device knows: whether it keeps its login key isn't said. The app makes a new one each time. The Mac app's session read in the Mac's code that it knows a device only by that key, so pairing again adds a second device ("Studio iPad 2") and the old one stays, with its permissions, until the person removes it. | **Waits for the kit and the owner; nothing is built.** Recommended by both sessions: keep the login key of a paired Mac with the same fingerprint and make only a new Face ID key. Then the Mac has one row, with fresh permissions. |
| K45 | 5 | §3; `RemoteContract/Link.swift` | (a) A handshake that is cut by a reset or an abort ends the link, and nothing says that it may be tried again. The stand-in and the Mac give up 5 seconds after the connection came, also in the middle of a slow handshake. (b) The certificate is taken from the trust object, which makes the system judge it in the middle of the handshake; that may be slow. | The app tries a cut handshake again, up to three times at each address within the same total time, and reads the certificate from the connection. The fingerprint check is the same. The Mac app's session has put both on its list for edition 6. |

## Edition 5 against the answers

Compared on 1 January 2027, `CHANGES.md` first. Nothing in it goes against an answer of the owner, so it was taken in. It settles K17 (American spelling). It doesn't have the owner's later decisions yet: K22 (no VPN), K23 (the icon), K27 (only the letters on the first page); those stay as decided. §2.7 still says to show nothing of states and presets; the owner has approved the drawing (K6).

What it changes for the app is the start of a show (§7.5), which is built with step 8.

## Edition 4 against the answers

| Where | The answer | Edition 4 | State |
|---|---|---|---|
| §2.3, "The app is too old" and "A code of another version" | one useful button on each failure screen | "Open App Store", left out until the app is in the App Store: then there is no button | **Decided:** "Scan again" when the code caused it, else "Try again", until the app is in the App Store |
| §2.5 | keep the notice until the question has been answered | it also goes away when a new show begins, and steps aside while "Reconnecting" or "busy" is shown | **Decided:** as in edition 4 |
