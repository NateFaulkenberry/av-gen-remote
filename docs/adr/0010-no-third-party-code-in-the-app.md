# 0010. No third-party code in the app

**Status:** accepted by the owner, 1 January 2027

**Context.** §11 forbids sending anything to anybody but the Mac.

**Decision.** Apple's frameworks and the kit only. Tools for building are allowed.

**Alternatives.** Libraries for the Keychain, QR codes or state.

**Rationale.** Apple's frameworks cover every need here; less to trust.

**Consequences.** We write a small Keychain wrapper.

**References.** Handoff §11
