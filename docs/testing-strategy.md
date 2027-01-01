# Testing strategy (proposed)

Test first: a failing test, the least code that passes, tidy, all tests again, commit.

| Kind | Runs on | Covers |
|---|---|---|
| Unit | Mac and simulator | every file in `vectors/`, the wrong cases too; typed state; waits; hold times; position; the table of refusals |
| Integration | Mac, against a real stand-in started by the test | pairing, login, resume, commands, every refusal the stand-in can give |
| UI | iPhone and iPad simulator, against a stand-in | the acceptance column of handoff §12, each permission off, VoiceOver names, largest text |
| Device | the owner's iPhone and iPad | Secure Enclave, camera, Local Network alert, Bonjour, Wi-Fi, cable |

**The stand-in in UI tests.** A test inside the simulator can't start a Mac program. A small Mac helper, on 127.0.0.1 only, starts stand-ins and types commands into them for the test. It is test equipment and never part of the app.

**Steady tests:** each test has its own stand-in on a free port; no fixed sleeps; time is a fake clock in unit tests.

**What the simulator can't show:** Local Network permission, Secure Enclave keys as on a device, camera, a real network. Passing there never counts as a device test.

The stand-in can't be made to send `busy`, `failed`, `link_slow` or a draft other than 1 by a typed command. Those are unit tests with made-up messages.

## Results so far

| Date | What | Result |
|---|---|---|
| 1 January 2027 | the kit's checks, edition 4 (`scripts/check-kit.sh`) | vectors 53 right, 0 wrong; test client 175 right, 0 wrong |
| 1 January 2027 | `RemoteCore`, 24 tests, every file in `vectors/`, all 63 of `messages.json` against the schema | pass |
| – | any device | not tried |
