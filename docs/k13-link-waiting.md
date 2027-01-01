# K13: how `Link.swift` fails

Written for: the author of the remote kit. Found in edition 2; the file is the same in edition 3.

**Where:** `standin/Sources/RemoteContract/Link.swift`, in `stateUpdateHandler`:

```swift
case .waiting(let e), .failed(let e): self.finish(wrong.value ? .notTheMac : .refused("\(e)"))
```

**What goes wrong:** the first `.waiting` ends the link for good. `finish` sets `ended`, cancels the `NWConnection` and calls `onEnd`. But `.waiting` isn't an end: the system says that the connection can't be made *now*, and that it may still try again.

**When it matters:** the first connection from a real iPhone or iPad. Apple's TN3179 says:
- the system may refuse the operation at once, before the person has answered the Local Network alert;
- the connection is then `.waiting`, and `currentPath?.unsatisfiedReason` is `.localNetworkDenied`;
- when the person allows it, the system tries the connection again by itself.

So with `Link`: scan the code, the alert opens, `Link` ends with `refused(…)`, the person taps Allow, and nothing is left to connect.

**A second fault, same line:** `refused("…")` holds only the error's text. The app can't tell "Local Network is off for this app" (§3: say so and link to Settings) from "nobody answers at this address".

**Shown by a run** (Mac, 127.0.0.1, `Link` and a plain `NWConnection` to a port where nobody listens):

```
0.01 s  plain NWConnection: waiting(POSIXErrorCode(rawValue: 61): Connection refused)
0.01 s  Link: END refused("POSIXErrorCode(rawValue: 61): Connection refused")
```

The plain connection stayed in `.waiting`; `Link` was over at the first one. **Not shown yet:** the alert itself. The simulator and the Mac test don't have it, so it will be tried on a device in step 3. In this run the plain connection also did not connect when a stand-in started later on that port, so a refused port needs a new try by the app; only the Local Network case is one to wait for.

**A possible fix:** on `.waiting`, look at `connection.currentPath?.unsatisfiedReason`. If it is `.localNetworkDenied`, report it as a state of its own and keep the connection. In every other case end as now.
