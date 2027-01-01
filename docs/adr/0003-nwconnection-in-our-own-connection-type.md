# 0003. NWConnection in our own connection type

**Status:** accepted by the owner, 1 January 2027

**Context.** §3 offers `Link.swift` but doesn't require it. `Link` treats `.waiting` as the end, which collides with the Local Network alert (K13).

**Decision.** `MacConnection`, with the same TLS, fingerprint, URL endpoint and exporter as `Link`. `.waiting` for Local Network is a state of its own, with a time limit.

**Alternatives.** `Link` unchanged (first pairing can fail on a phone). `NetworkConnection` (reported WebSocket fault). `URLSession` (gives no TLS exporter).

**Rationale.** The same contract on the wire, and right on a real phone.

**Consequences.** We must test the fingerprint check ourselves: another key, and nothing sent.

**References.** Handoff §3, §4; https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy
