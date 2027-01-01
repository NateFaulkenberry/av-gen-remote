# Research report

1 January 2027. Facts marked **(page)** were read on the page itself. The others come from search results about that page and are to be checked when the step that uses them begins.

## 1. Findings that change what we build

**Local network** ([TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)) **(page)**
- An outgoing TCP connection to a local address needs the permission, and so does Bonjour. A VPN interface is not a "local network".
- No API tells whether access was given. A refused `NWConnection` is `.waiting` with the path reason `localNetworkDenied`. A refused browser is `.waiting` with the DNS error -65570.
- The system may refuse before the person has answered, and tries again by itself when access is given. So `.waiting` must not count as a failure at once (K13).
- In the background, with no answer yet, it is refused without an alert.
- The simulator doesn't have this permission. It can be tested on a device only.

**Network framework**
- The newer `NetworkConnection` needs iOS 26 ([WWDC25](https://developer.apple.com/videos/play/wwdc2025/250/)). A developer reports that its WebSocket receive fails on ping and pong ([forum](https://developer.apple.com/forums/thread/808899)). We stay with `NWConnection`, which the handoff names and the stand-in proves.
- Developers report that iOS 26.0 and the 26.1 beta cancelled TLS connections to local devices with self-signed certificates while iCloud Private Relay was on ([forum](https://developer.apple.com/forums/topics/app-and-system-services?page=3&sortBy=newest&sortOrder=DESC)). No answer from Apple was found. This is exactly our kind of connection, so it is a device test.

**Background.** A connection doesn't survive suspension ([Apple DTS on the forum](https://developer.apple.com/forums/thread/757385)). Handoff §9 already closes it on leaving and resumes on return. We ask for no background mode.

**Keys.** CryptoKit's Secure Enclave keys aren't stored by the system; the app keeps `dataRepresentation` in the Keychain ([Apple](https://developer.apple.com/documentation/security/protecting-keys-with-the-secure-enclave)). This agrees with handoff §4.2.

**Device name.** From iOS 16 on, `UIDevice.name` gives "iPhone" ([Apple](https://developer.apple.com/documentation/uikit/uidevice/name)). See K2.

**iPad windows.** iPadOS 26 and later ignores `UIRequiresFullScreen`; apps should support every orientation and size ([TN3192](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key)). See K8.

## 2. Platform practice

- **State:** `@Observable` models owned by the app and passed through the environment ([Apple](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app)); coming and going from [`ScenePhase`](https://developer.apple.com/documentation/swiftui/scenephase).
- **Concurrency:** Swift 6 mode; main actor by default in the app target; an actor for the connection ([WWDC25](https://developer.apple.com/videos/play/wwdc2025/268/), [migration guide](https://www.swift.org/migration/documentation/swift-6-concurrency-migration-guide/dataracesafety/)).
- **Tab bar:** on iPhone it floats at the bottom, on iPad it stands at the top ([HIG](https://developer.apple.com/design/human-interface-guidelines/tab-bars)). Both match the approved screens. Apple advises little custom glass ([HIG](https://developer.apple.com/design/human-interface-guidelines/materials)).
- **Accessibility:** our slider shows itself to VoiceOver as a system slider through `accessibilityRepresentation`; a hold needs another way to do it, so the hold button gets a named action with a question before it ([WWDC21](https://developer.apple.com/videos/play/wwdc2021/10119/), [WWDC26](https://developer.apple.com/videos/play/wwdc2026/220/), `STYLE.md`).
- **Tests:** Swift Testing for unit and integration tests. Xcode 27.3 adds UI tests in Swift Testing ([release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_3-release-notes)), but a developer reports that the second launch in a bundle fails in beta 2. UI tests stay in XCTest for now.

## 3. Privacy and the App Store

- **Permissions:** Local Network and camera only. Face ID and Bluetooth wait for their planned stages.
- **Privacy manifest:** needed, with a reason for each listed API we use ([TN3183](https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest)). Data collected: none.
- **Encryption:** encryption built into the system is typically exempt ([Apple](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations)). We use only Apple's. The answer is the owner's to give.
- **Review:** an app that controls something else must be testable by the reviewer ([guidelines](https://developer.apple.com/app-store/review/guidelines/)). The Mac's side doesn't exist yet, so an App Store release isn't possible now. Internal TestFlight is.
- **SDK:** uploads need Xcode 26 or later with an iOS 26 SDK; no later requirement is announced ([Apple](https://developer.apple.com/news/upcoming-requirements/)) **(page)**.

## 4. Build machines

GitHub's `xcode-27` image ([contents](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)) **(page)**: macOS 27.0.1; Xcode 27.0, 27.1 (default), 27.2 and 27.3; iOS simulators 27.0, 27.1 and 27.2, **none for 27.3**. SwiftFormat, xcbeautify and `gh` are there; SwiftLint and XcodeGen are not. CI will choose Xcode 27.2 by name.

## 5. Dependencies and technology

| Need | Choice | Why not something else |
|---|---|---|
| Connection | Network | named by the handoff |
| Keys, signatures | CryptoKit, Security | named by the handoff |
| QR code | VisionKit or AVFoundation, Apple's | no library needed; choose in step 3 |
| Byte formats, state joining | the kit's `RemoteContract`, as a local package | the same code that both sides are tested with |
| Project file | an Xcode project with synchronised folders | no generator to install |
| Format | SwiftFormat, in CI and locally | already on the build machine |

**No third-party code goes into the app.**

## 6. Risks

| Risk | Effect | What we do |
|---|---|---|
| The Mac's side isn't written | nothing is proved against the real AV Gen | typed protocol layer; keep the kit's edition in one place; say so in every report |
| `proposed` parts of the contract change | rework | only the protocol layer knows field names |
| Self-signed TLS on a real phone (section 1) | no connection | try on both devices as soon as step 3 works |
| Local Network alert | first pairing fails | own connection type; device test |
| Stand-in on a real network was never tried (`--listen --announce`) | device tests start late | try it at the start of step 3 |
| Devices not connected; no development certificate on this Mac | device tests can't start | needs the owner |
| Cable over USB is unknown (§3) | that path may not exist | try on a device after Wi-Fi works |
| UI tests that depend on time | tests fail now and then | fake clock in unit tests; UI tests wait for states, never for seconds |
