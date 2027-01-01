# Changes

The kit has an edition number. The protocol has a version (1) and, until it is final, a draft number: the newest edition that changed the protocol, now 1. Each edition lists what changed under **Added**, **Changed**, **Removed** and **Clarified**, with section numbers. If an edition changes the protocol, its entry says so first, because an app built to the draft before may break.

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
