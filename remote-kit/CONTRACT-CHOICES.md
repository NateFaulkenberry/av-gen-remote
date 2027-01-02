# Choices in protocol draft 5

Written for: the agent that builds the Mac's side. All of this is from edition 1, except 38 and 39, which edition 4 spelled out without changing a message, and 40 to 44, which edition 5 added. The plan left these open, or said them in words only. Each is now part of the contract; the iOS app is being built to it. If one can't or shouldn't be built, say so before you start: a change needs a new edition. "Proved" means: run between the kit's stand-in and test client.

## Bytes

| # | Choice | Why |
|---|---|---|
| 1 | Binary values in JSON: base64url, no padding, strict, everywhere. The message desk's hex hash is turned into this at the edge | one rule; safe in the code's text |
| 2 | Public keys X9.63 uncompressed (65 bytes); signatures DER | what CryptoKit and Security give on both sides |
| 3 | Fingerprint: SHA-256 of the 91-byte DER SubjectPublicKeyInfo, not of the certificate | the certificate can be made again with the same key |
| 4 | Signed bytes: 4-byte length, most significant first, before each field; the first field names the use | no two lists give the same bytes; a signature for one use is no good for another |
| 5 | Session value: TLS exporter, label `EXPORTER-avgen-remote`, no context, 32 bytes, and **in every signature and proof** together with the fingerprint | a relay in the middle has other values |
| 6 | The pairing proof covers both keys, name and kind. `paired` gives a new nonce; login follows on the same connection | nothing can be swapped on the way; no second connection |
| 7 | The Face ID key is optional at pairing | phones without Face ID can still watch and control |
| 8 | Text hash: SHA-256 of the UTF-8 as stored by the desk, nothing normalized. The app works it out itself | approval is for what was shown |

## Pairing code and Bonjour

| # | Choice | Why |
|---|---|---|
| 9 | `avgen-remote:1?k&s&i&m&p&h…`, at most 1,024 bytes, unknown fields ignored, a field twice is a fault | short enough for a QR code; room to grow |
| 10 | No expiry in the code. The Mac alone decides | the clocks may differ |
| 11 | Instance name and `id` = the same 8 random bytes, kept with the Mac's key; `v=1` | the announcement names nobody |
| 12 | The port is in the code and in Bonjour, never assumed. Suggested default: 47117 | a taken port doesn't break the app |

## Messages and state

| # | Choice | Why |
|---|---|---|
| 13 | WebSocket subprotocol `avgen.remote.v1`; the Mac refuses a connection without it. Path `/` | other WebSocket programs are turned away early |
| 14 | `hello.draft` = the number of the newest edition that changed the protocol, now 5, until the contract is final | version 1 stays 1, and a kit edition that changes only words or pictures breaks nothing |
| 15 | State by merge patch; `whole`, `full`, `more`; no `null` as a value | small changes, and a resume that can't leave old fields behind |
| 16 | `seq` is one number for the epoch. A resume sends each part that changed since, whole. A permission change since then: full state | the Mac needs one number for each part, no history |
| 17 | On a resume, a part this device may see but that is closed now (the conversation) is sent as `null` | else the phone would keep an old conversation |
| 18 | Meters are a message of their own without a number | they may be dropped |
| 19 | Position as `at` + `clock`; sent on change and every 5 s | no traffic while a song plays |
| 20 | `clock`: ms since the epoch began, a steady clock | the time of day may jump |
| 21 | The Mac answers `ping` also while the app's main thread is busy, with `busy_ms` | the phone can tell "busy" from "gone" |
| 22 | Silence: 3 s releases buttons, 10 s closes | the plan had the release, but not for a connection that just goes quiet |

## Commands

| # | Choice | Why |
|---|---|---|
| 23 | Order of checks: form, rate, same id, known, permission, arguments, `seen`, queue, age, then at execution: age and permission again, loading, agent or take, the command's own | the refusal is the same on both sides |
| 24 | `seen` is required for `play`, the cues, `show.start` and `projection.start`. Never for pause and stops. A device's own changes don't count | stopping is always possible |
| 25 | Each command has a `ttl`; `age` is for one sent again. Answers are kept per device for 2 minutes. Same id, other content: `id_reused` | run once, also over a broken connection |
| 26 | A newer `control.set` takes the waiting one's place; the old one gets `done`, `replaced` | no answer is lost |
| 27 | `quiet` moves | half the traffic while a slider moves |
| 28 | `cue` is done when loading begins; `project.loading` and `project.load_error` tell the rest | loading can take long |
| 29 | `show.start` takes `save` (see 41). `show.stop` leaves the projection open | as the Mac's own buttons |
| 30 | A control held at the Mac: `by` and `held` say who: `mac`, `you` or `other` with a name | the phone needs no device ids of others |

## Added to the plan's list

| # | Added | Why |
|---|---|---|
| 31 | `face.challenge` (for `prompt` or `approve`): 32 random bytes, 60 s, once, one open per connection. Used up by a wrong signature too | the plan named the signature, not where its random value comes from |
| 32 | `prompt.lock` | the app locks when it leaves the screen |
| 33 | `door.approve` is refused with `not_read` until this device has read that message | approval without the text must not be possible |
| 34 | `door.read` gives the hidden characters with their place in Unicode scalars | both sides mark the same ones |
| 35 | Pictures: 4 bytes transfer, 4 bytes offset, at most 16,384 bytes of data | small pieces, so a button never waits long |
| 36 | `pairing` before `paired` | the phone can say "Choose Allow on the Mac" |
| 37 | Part `app` with `window` and `wait`; `show.mac_asks` | reasons the phone must be able to show |
| 38 | **The Mac must take `show.mac_asks` away when the question was answered at the Mac**, or is over because a new show began. It does so as with every field: `null` in the next `state` | the phone keeps the notice until then. Edition 1 didn't say it, and the stand-in did it only at the next show |
| 39 | `pair.name`: 1 to 64 Unicode scalars, any characters. Two devices may have the same name | iOS gives the app only "iPhone", so the person types it. Recommended: mark hidden characters in it where you ask for Allow |

## The start of a show, from edition 5

| # | Choice | Why |
|---|---|---|
| 40 | `show.prepare` always gives `unsaved` and `can_save`. `can_save` is false when the project has no file yet | the phone must not offer a save that can't work. Choosing a place for a new project needs the Mac |
| 41 | Unsaved changes and no `save`: `unsaved`, and nothing starts. `"save": false` starts unsaved | no silent start with unsaved work |
| 42 | A save that fails, or a view that can't change to Full: `failed`, with the reason as `say`. No show. The same `failed` for a cue whose save fails | the person in the hall must know why |
| 43 | The ticket and `ttl` are checked with the time the command **arrived**. Order: ticket, `changed`, `not_ready`, `unsaved`, save, then `not_allowed` and `not_ready` once more, view, start. One answer, at the end. Meanwhile `busy` for cues, `show.prepare` and another `show.start`. If the phone is lost while it saves, the start goes on | a slow disk must not use up the ticket |
| 44 | The rates are upper limits. Send less when a show needs the time; `pong` must still come | the picture comes first |

## For your tests

- Run `testclient`'s steps against your service. It now starts the stand-in itself and types commands into it, so the steps need a small adapter.
- `vectors/` has every calculation with right and wrong cases. `make-vectors --check <folder>` checks them with the stand-in's code.
- The stand-in's refusal words are in `Generated.swift`. Use the same `why`; `say` may be worded better.
