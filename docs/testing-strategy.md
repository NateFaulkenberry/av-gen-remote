# Testing strategy (proposed)

Test first: a failing test, the least code that passes, tidy, all tests again, commit.

| Kind | Runs on | Covers |
|---|---|---|
| Unit | Mac and simulator | every file in `vectors/`, the wrong cases too; typed state; waits; position; the table of refusals |
| Integration | Mac, against a real stand-in started by the test | pairing, login, resume, commands, every refusal the stand-in can give |
| UI | iPhone and iPad simulator, against a stand-in | the acceptance column of handoff §12, each permission off, VoiceOver names, largest text |
| Device | the owner's iPhone and iPad | Secure Enclave, camera, Local Network alert, Bonjour, Wi-Fi, cable |

**The stand-in in UI tests.** A test inside the simulator can't start a Mac program. `scripts/standin-helper.py`, on 127.0.0.1 only, starts stand-ins and types commands into them for the test. It is test equipment and never part of the app. `scripts/test-app.sh "iPhone 18 Pro"` starts it, runs the UI tests and stops it.

**Settings for UI tests.** In Debug builds only: `AVGEN_FORGET_ALL` starts the app as on the first day, and `AVGEN_CLIPBOARD` gives it the text to paste. In the simulator only: `AVGEN_FACE` says what came of the look at the face ("no", "changed", "locked", "none"); without it every look is a yes. The simulator can't show iOS's "Allow Paste" question and refuses at once, so **real pasting is tried on a device only**.

**Steady tests:** each test has its own stand-in on a free port; no fixed sleeps; time is a fake clock in unit tests.

**The one thing that is repeated:** on GitHub's iPhone simulator the test tool twice didn't notice that the app had closed. Its own log shows that Xcode saw the app end after 0.5 and 0.6 seconds, while the tool went on saying "Running Foreground" for 60 seconds, and then failed with "Failed to terminate". `scripts/test-app.sh` runs such a test once more, and says so, but only if nothing else failed in the run. Any other failure is a failure. Both results stay with the run.

**What the simulator can't show:** Local Network permission, Secure Enclave keys as on a device, camera, "Allow Paste", a real network. Passing there never counts as a device test.

The stand-in can't be made to send `busy`, `failed`, `link_slow` or a draft other than 1 by a typed command. Those are unit tests with made-up messages.

## Results so far

| Date | What | Result |
|---|---|---|
| 1 January 2027 | the kit's checks, edition 4 (`scripts/check-kit.sh`) | vectors 53 right, 0 wrong; test client 175 right, 0 wrong |
| 1 January 2027 | `RemoteCore`, 24 tests, every file in `vectors/`, all 63 of `messages.json` against the schema | pass |
| 1 January 2027 | the kit's test client over our own connection (`scripts/check-connection.sh`) | 175 right, 0 wrong |
| 1 January 2027 | `RemoteCore`, 66 tests: also pairing, login and every failure of §2.3, against a real stand-in | pass |
| 1 January 2027 | UI tests of step 3, iPhone 18 Pro and iPad Pro 11-inch, iOS 27.3 simulators, 7 tests on each | pass |
| 1 January 2027 | **iPhone 11, the stand-in on the same Wi-Fi:** reading the code with the camera, pairing, login key in the Secure Enclave, login | works |
| 1 January 2027 | **The Local Network question on that iPhone:** while it was open, iOS said "local network denied" (POSIX 50) twice and the connection waited; 3 seconds later it was ready by itself, without `retry()` | as §3 expects |
| 1 January 2027 | **The same iPhone:** connecting by itself after the app was started again, and after it was left and opened again | works |
| 1 January 2027 | **On the Mac only:** a real Bonjour announcement turned into an address and port (`bonjourGivesAnAddress`); a paired stand-in found at a new port, also with an impostor announcing its id | works |
| 1 January 2027 | **Bonjour on the iPhone 11 (K15):** the phone was paired with the stand-in on port 64312; the stand-in was started again on port 64325 with the same identity; the phone logged in there without a new code | works: the way in §3, a plain connection and `currentPath?.remoteEndpoint`, gives an address that can be used |
| 1 January 2027 | **The same iPhone:** the only Mac was forgotten, "No Mac yet" came back, and it paired with another Mac | works |
| 1 January 2027 | **The same iPhone, an old Mac that is gone:** refused, looked for during 5 seconds, then "Studio Mac doesn't answer" | as meant; it showed K26 |
| 1 January 2027 | **The same iPhone, pasting:** "Allow" with a text that is no code, and "Don't Allow" | no code is taken from it; "AV Gen couldn't read the code" and "Scan again" |
| 1 January 2027 | **The same iPhone, Local Network turned off in Settings, a known Mac:** iOS refused at once (POSIX 50), and only "Connecting" was seen, because we waited 60 seconds and not the 5 of §3 | **our mistake**, corrected |
| 1 January 2027 | **The same again after the correction:** the message came, "Open Settings" led to the switch, and after turning it on the app connected by itself | works |
| 1 January 2027 | **iPad (10th generation), iPadOS 27.2.1:** "Don't Allow" at the Local Network question, which was open for 4 seconds and was not hurried; then the message | works |
| 1 January 2027 | **The same iPad, pairing when Local Network was refused earlier (K28):** the message after about 5 seconds; then Local Network turned on in Settings, and it went on by itself, paired and logged in | works, as the owner saw it; the stand-in's log has the pairing and the login |
| 1 January 2027 | `RemoteCore`, 97 tests, and 10 UI tests each on iPhone 18 Pro and iPad Pro 11-inch, iOS 27.3 simulators: also the read-out live, minimized, busy and lost, in the dark, with the largest text, and with the iPad on its side | pass |
| 1 January 2027 | `RemoteCore`, 123 tests: also every command of step 5 against a real stand-in | pass |
| 1 January 2027 | UI tests of steps 3 to 5, iPhone 18 Pro and iPad Pro 11-inch, iOS 27.3 simulators, 14 tests on each. The first run on the iPad found that a tap in the open "Look" menu was lost when the Mac sent something at that moment; the menu is now made anew only for its own values | pass |
| 1 January 2027 | **Controls on the iPhone 11:** the owner was given a list to try by hand (sliders, menu, switch, buttons, leaving the app with a button down, the transport) and had no complaints. Seen for certain: "Held at the Mac" under Fog, and all controls held while an agent worked and while a take played | works; not tried on the iPad |
| 1 January 2027 | Step 6: `RemoteCore`, 133 tests; UI tests, 17 on each of the two simulators | pass |
| 1 January 2027 | Step 7: `RemoteCore`, 145 tests, one of them back within 3 s after `cut` with a real stand-in; UI tests, 19 on each of the two simulators | pass |
| 1 January 2027 | **Set list and coming back on the iPhone 11, by the owner:** cue, Cancel, Next and Previous; the question about unsaved changes, both buttons. The connection was cut: back after 1 s, resumed. The stand-in was stopped for 20 s and started again on another port: back 2 s later without a new code, "Reconnecting" seen meanwhile | works; not tried on the iPad |
| 1 January 2027 | **Edition 5 of the kit:** its own checks; its test client over our connection; 145 core tests; 19 UI tests on each of the two simulators | vectors 53 right; client 202 right, 0 wrong; over our connection 202 right twice, after one run with 1 wrong beside other tests, whose line wasn't kept (perhaps K25); the rest pass |
| 1 January 2027 | Step 8: `RemoteCore`, 161 tests; UI tests, 22 on each of the two simulators. The position test of step 4 failed once on GitHub: when paused, the stand-in stamps the moment of sending, not of the pause. It now compares two messages sent while playing | pass |
| 1 January 2027 | **The show on the iPhone 11 and the iPad (10th generation), by the owner:** both were connected to one stand-in. "SHOW ON" works; the projection starts and stops by holding | works; letting go too early does nothing, the taps are felt and the screen stays on (iPhone); controls and set list work on the iPad. Saving first and losing the connection during a show weren't tried |
| 1 January 2027 | A swipe that began on a hold button and then rested there started the projection. Found with a new UI test, and fixed. UI tests, 23 on each of the two simulators | pass |
| 1 January 2027 | **The iPad's tab bar wobbles once more after the marker has landed** (seen by the owner). Measured in the owner's film, its width goes from 34% of the bar to 36, 31 and back to 34, about half a second later. A bare `TabView` without anything of ours does the same on the iPad simulator, 35 to 32 and back | the system's own animation; nothing changed |
| 1 January 2027 | Step 9: UI tests, 23 on the iPhone 18 Pro simulator and 25 on the iPad Pro 11-inch simulator, upright and turned | pass |
| 1 January 2027 | **The iPad's columns on the iPad (10th generation), by the owner:** three columns; the speed tiles were partly behind the transport. They were moved, and the new layout was approved | works |
| 1 January 2027 | **Two protections of the hold buttons never worked:** the page wasn't held still during a hold, and sliding off the button didn't cancel it. SwiftUI puts the touch on the whole screen, so the page wasn't found and the button was measured as the whole screen. Two UI tests failed for it, then both were fixed. The projection tries by the owner were before this fix | pass |
| 1 January 2027 | Step 10: `RemoteCore`, 162 tests; UI tests, 26 on the iPhone 18 Pro simulator and 28 on the iPad Pro 11-inch simulator | pass |
| 1 January 2027 | **The holds after their fix, and the pages Orchestrator and Messages, on a device, by the owner:** sliding off starts nothing, a hold that drifts starts the projection and the page stands still | works; the holds were then replaced by ordinary buttons (K36) |
| 1 January 2027 | Ordinary buttons for the projection and the show (K36): `RemoteCore`, 161 tests; UI tests, 25 on the iPhone 18 Pro simulator and 27 on the iPad Pro 11-inch simulator | pass |
| 1 January 2027 | GitHub, #16: two UI tests failed on slow machines. The stand-in took more than 15 seconds to start and the helper handed over an empty code, which the app rightly refused; the helper now waits 50 seconds and then reports it. On the iPhone the machine froze, the connection was lost and the sheet closed as designed, while the test tool waited for its button. The suite has grown, so a job may take 45 minutes instead of 30 | fixed in the helper; the freeze is the machine |
| 1 January 2027 | **Saving first, and losing the connection during a show, on the iPad (10th generation), by the owner:** the project was saved, then the show began; the stand-in was silent for 25 seconds and the iPad was back 2 seconds after it | works; the words for the time were changed (K37). A save that fails wasn't tried on a device |
| 1 January 2027 | The font licenses in Settings (K9) and the new words for the time (K37): `RemoteCore`, 162 tests; all UI tests on both simulators. The license pages were opened and read on the iPad simulator. Later runs **skipped** that test, on both: for minutes after a simulator has started, Settings knows no app at all. `scripts/check-app-contents.sh` checks the license files in every build | pass; the license pages not yet seen on an iPhone or on a device |
<<<<<<< HEAD
| 1 January 2027 | Step 11, writing and approving, with a software key in place of Face ID: `RemoteCore`, 187 tests, also a text that changed, the wrong key, hidden characters in a text and in a program's name, and a connection that ends in between. UI tests, 31 on the iPhone 18 Pro simulator and 33 on the iPad Pro 11-inch simulator; the blue dot was drawn anew after that, and only the approving test was run again | pass; **not tried with a real Face ID key** |
| 1 January 2027 | Step 11 after a review: a message with hundreds of hidden characters could crash the app; writing could stay open at the Mac when the connection was lost before the app was left; news for the Messages page could be dropped while a project loaded, the Mac was busy, or a face was looked at, and after the iPad's window changed its layout. Each fix has a test, except the crash, which was measured in a program of its own with the phone's stack size (20,000 pieces). `RemoteCore`, 197 tests; UI tests, 31 on the iPhone and 33 on the iPad simulator. One failed on the iPad, because the new tab icon grew with the largest text; after the correction the five writing tests were run again on both | pass |
=======
| 2 January 2027 | GitHub, `main` after #17 and #18, both red, and #19: a different test each time. Twice a value arrived just after the 10 seconds a test waited for it; one look at the page had taken up to 30 seconds. That wait is now 60. Twice the stand-in didn't answer a local connection for more than 60 seconds while pairing; the app gave up after 60 as designed. Once Xcode couldn't start the app | the wait is fixed; machines that stand still for a minute can still fail a run |
| 2 January 2027 | GitHub, #19: the iPad job ran into its 45 minutes. In about half of the fresh starts on the iPad simulator, here as well, the test tool never hears that the animations are over after a turn on the Messages page, and waits a minute at every step. Looked at with the debugger: the app is at rest (0.6 % of the processor), the page is right, and the only animations left are those inside Apple's tab bar, so that is the likely cause; it isn't proved. The turning now comes last in that test: two such waits at most instead of seven | 6 of 6 pass on the iPad; not tried on a device |
>>>>>>> patient-tests
