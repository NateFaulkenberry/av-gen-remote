# 0005. Secure Enclave keys, Keychain on this device only

**Status:** proposed, 1 January 2027

**Context.** Handoff §4.2 settles the two keys.

**Decision.** As §4.2. The fingerprint is the only trust. Software keys are compiled only for the simulator, so a device build can't contain them. The pairing secret is never stored; secret types print as "hidden".

**Alternatives.** Software keys with a run-time switch (could reach a release).

**Rationale.** Settled by the handoff.

**Consequences.** Pairing doesn't move to a new phone; the person pairs again.

**References.** Handoff §4.2, §11; https://developer.apple.com/documentation/security/protecting-keys-with-the-secure-enclave
