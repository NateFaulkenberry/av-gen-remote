# 0001. Three layers in one app, with the kit's library unchanged

**Status:** proposed, 1 January 2027

**Context.** One code base must serve iPhone and iPad, and the contract may still change.

**Decision.** The app, a package `RemoteCore`, and the kit's `RemoteContract` as a local package. See `docs/architecture.md`.

**Alternatives.** Everything in the app target (protocol tests would need a simulator). Our own copy of the byte formats (two versions to keep equal).

**Rationale.** `RemoteCore` also builds for the Mac, so its tests run fast and can start the stand-in.

**Consequences.** Field names live in one place. A new kit edition replaces one folder.

**References.** Handoff §0, §12; docs/architecture.md
