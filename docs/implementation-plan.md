# Implementation plan

Follows handoff §12, edition 5. Each step is a branch and a pull request; `main` always builds.

| # | Step | Done when | Waits for |
|---|---|---|---|
| 1 | Stand-in and test client | **done, 1 January 2027:** see `docs/testing-strategy.md` | – |
| 1b | Repository, project, CI, ADRs | **done, 1 January 2027** (pull request 1) | – |
| 2 | Bytes, pairing code, state joining | **done, 1 January 2027:** every vector passes, wrong ones too | – |
| 3 | Pairing and login | **Done, 1 January 2027, on the simulators, an iPhone 11 and an iPad (10th generation).** Pairs from the simulator; another fingerprint sends nothing; the name is asked for before the camera; each case of §2.3 has its screen; forget a Mac. Then the same on a device, with the Bonjour address (K15) proved and reported | signing; the devices |
| 4 | Read-out | **Done on the simulators, 1 January 2027:** position within 0.15 s; gray at once after a lost connection, and after 5 s of silence; busy; minimized. Not tried on a device yet | 3 |
| 5 | Controls and transport | **Done on the simulators, 1 January 2027:** all four kinds; held, agent and take lines; "Control" off; no controls; play, pause, stop and moving in the song; states and presets. That a button goes up when the app leaves the screen is proved by a core test with a fake connection, not by hand. Tried by the owner on the iPhone 11, no complaints; not on the iPad yet. The set list's tab came with step 6 | 4; also the two cards for states and presets, as in the approved drawing (K6) |
| 6 | Set list | **Done on the simulators, 1 January 2027:** loading and Cancel, unsaved changes, a missing file, the end of the list, a late cue. Unsaved changes during a show came with step 8. Tried on the iPhone 11 | 5 |
| 7 | Coming back | **Done on the simulators, 1 January 2027:** `cut`, `busy`, `quit`, `remove`, restart with `--keep`. Tries again after 0.5, 1, 2, 4 and then every 5 s, from one try to the next, as long as the app is on the screen; resumes; sends commands without an answer again with the same id. Tried on the iPhone 11 | 4 |
| 8 | Show and projection | **Done on the simulators, 1 January 2027:** a tap starts and stops the projection and the show (K36, first built as a hold); not ready; saving first, a save that fails and a slow one; the time in the header; the question at the Mac; "Start and stop" turned off in the middle; lost during a show; unsaved changes during a show. An old ticket is proved by core tests. Tried on the iPhone 11 and the iPad | 7 |
| 9 | iPad | **Done, 1 January 2027, on the simulator and the owner's iPad:** three columns from 1,100 points, two from 700 as in the approved drawing (K8), below that the phone's layout. Each column scrolls by itself. With the largest text sizes one column fewer, so that no word is broken. An open sheet stays when the iPad is turned. The owner tried it on the iPad and had the speed tiles moved (K34). A window narrower than 700 points isn't covered by a test | 8 |
| 10 | Each permission off | **Done on the simulators, 1 January 2027:** all four that can be off, each page with its words; the pages Orchestrator and Messages, and on a wide iPad the switch to them | 9 |
| – | First version: TestFlight, device tests | the owner's iPhone and iPad | App Store Connect; an iOS 26 simulator |
| 11 | Writing and approving (planned) | **Built, and tested on the simulators with a software key. Waits for the owner's yes to the words of K38 (b) and (c)**, and for a try with a real Face ID key and a real Touch ID key. The Mac app can't do this yet (read in its code by its session, 2 January 2027), so the try is against the stand-in | all above |
| 12 | Bluetooth (planned) | `--slow`, then a device | Bluetooth needs a service id from a later edition (§3) |

The Orchestrator and Messages tabs show their "is off" page as long as their permission is off, as §2 requires.

Every step also needs: VoiceOver names, largest text, reduced motion, dark and light.
