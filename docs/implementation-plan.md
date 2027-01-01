# Implementation plan

Follows handoff §12, edition 4. Each step is a branch and a pull request; `main` always builds.

| # | Step | Done when | Waits for |
|---|---|---|---|
| 1 | Stand-in and test client | **done, 1 January 2027:** see `docs/testing-strategy.md` | – |
| 1b | Repository, project, CI, ADRs | a pull request turns green | – |
| 2 | Bytes, pairing code, state joining | every vector passes, wrong ones too | 1b |
| 3 | Pairing and login | pairs from the simulator; another fingerprint sends nothing; the name is asked for before the camera; each case of §2.3 has its screen; forget a Mac. Then the same on a device, with the Bonjour address (K15) proved and reported | signing; the devices |
| 4 | Read-out | position within 0.15 s; gray 5 s after `cut` | 3 |
| 5 | Controls and transport | all four kinds; held, agent and take lines; a button goes up when the app leaves | a drawing of states and presets, approved, only if they are to be shown (K6) |
| 6 | Set list | loading, unsaved, missing, end of list, a late cue | 5 |
| 7 | Coming back | `cut`, `busy 5`, `quit`, `remove`, restart with `--keep` | 4 |
| 8 | Show and projection | hold; old ticket; not ready; permission off in the middle | 7 |
| 9 | iPad | three columns from 1,100 points, else the phone's layout; two columns from 700 after the owner's yes | the owner's yes to pictures of the two-column layout (K8) |
| 10 | Each permission off | every page says where to turn it on | 5–9 |
| – | First version: TestFlight, device tests | the owner's iPhone and iPad | App Store Connect; an iOS 26 simulator |
| 11 | Writing and approving (planned) | as §12 | all above |
| 12 | Bluetooth, then VPN (planned) | `--slow`, then a device | Bluetooth needs a service id from a later edition (§3) |

Until step 11, the Orchestrator and Messages tabs are there and show their "is off" page, as §2 requires.

Every step also needs: VoiceOver names, largest text, reduced motion, dark and light.
