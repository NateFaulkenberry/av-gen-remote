# Changes

The kit has an edition number. The protocol has a version (1) and, until it is final, a draft number: the newest edition that changed the protocol, now 1. Each edition lists what changed under **Added**, **Changed**, **Removed** and **Clarified**, with section numbers. If an edition changes the protocol, its entry says so first, because an app built to the draft before may break.

## Edition 4, 1 January 2027

**The protocol did not change. `draft` stays 1.** This edition answers the 15 questions (K1 to K15) from the app's agent. It has no new pictures.

- **K1, added:** the projection row and its hold button also when no show runs (2.1, 7.5). A new recording.
- **K2, added:** a field for the device's name before pairing; what the protocol allows in it (2.2).
- **K3, K4, added:** the words and the button for every failure, also Local Network and camera refused (2.3).
- **K5, added:** the way to the list of Macs, and forgetting one (2.4).
- **K6, clarified:** scene states and presets: build the commands, show nothing yet (2.7).
- **K7, added:** the notice for a question that waits at the Mac (2.5). **Clarified for the Mac's side:** it takes `show.mac_asks` away when the question was answered. That is how every field already works, so no message changed, but edition 1 didn't say it and the stand-in did it too late. New in the stand-in: type `answer`. A new recording.
- **K8, clarified:** iPhone in portrait only; iPad by the window's width. Two columns wait for the owner's yes to pictures (2.6).
- **K9, clarified:** the font licences go into the app's page in the Settings app (`brand/USE.md`).
- **K10, changed:** the symbol table in `style/STYLE.md` follows the screens.
- **K11, changed:** "Held at the Mac" and "Studio iPad is moving this" in `style/STYLE.md` and section 2, as on the screens.
- **K12, changed:** the words for a permission that is off, as on the screens (section 2).
- **K13, changed:** `Link.swift` no longer gives up while the Local Network question is open. New: `patience`, `onWaiting`, `retry()` and the end `localNetworkDenied`; a `switch` over `Link.End` needs the new case. New checks in the test client, with a faked waiting (section 3).
- **K14, clarified:** which test files with keys may be committed, and that they never ship (section 12).
- **K15, unchanged:** turning a Bonjour result into an address stays "not proved" until it was tried on a device (section 13).

## Edition 3, 1 January 2027

**The protocol did not change. `draft` stays 1.** Three sentences for the person now say that they mean the Mac. Choose by `why`, as before; `say` is only wording.

- **Changed:** the screen and its text "AV Gen was closed" are now "AV Gen was closed on the Mac" (`screens/2-read-out-and-connection-…png`; section 8.2, `closing`).
- **Changed:** the `say` of `closing` is now "AV Gen is closing on the Mac." (section 8.2).
- **Changed:** the `say` of `unknown_command` is now "AV Gen on the Mac doesn't know this command." (section 8.1).
- The examples with these sentences were recorded again. Nothing else changed.

## Edition 2, 1 January 2027

**The protocol did not change. `draft` stays 1; an app built to edition 1 needs only the new name.**

- **Changed:** the iPhone and iPad app is called **"AV Gen"**, not "AV Gen Remote" (sections 0, 2 and 3; `brand/USE.md`, `style/STYLE.md`). The display name and the four permission texts are new.
- **Changed:** the icon masters are now named `AVGen-iOS-…-1024.png`. The pictures are the same.
- **Clarified:** what the edition and the draft number mean (section 0). The schema's title and `$id`, and a constant in the Swift library (`contractDraft`), now say "draft".
- **Clarified:** when to ask for an update of which side (section 4.4).
- **Not changed:** the Bonjour type, the subprotocol, `avgen-remote:` in the pairing code, and the signed texts `avgen-remote/1 …`. Vectors and recordings are the same files as in edition 1.

## Edition 1, 1 January 2027

The first edition, written before the Mac's side. Nothing to compare with.
