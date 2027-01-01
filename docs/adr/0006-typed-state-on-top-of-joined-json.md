# 0006. Typed state on top of joined JSON

**Status:** proposed, 1 January 2027

**Context.** State comes as merge patches with unknown fields allowed.

**Decision.** Join as JSON with the kit's `RemoteState`, then read typed values from it. A wrong field makes that value missing; it never stops the app.

**Alternatives.** Decode each patch into types (can't tell "missing" from "taken away").

**Rationale.** The joining stays the code that the vectors test.

**Consequences.** Input from the Mac is checked in one place.

**References.** Handoff §5, §6
