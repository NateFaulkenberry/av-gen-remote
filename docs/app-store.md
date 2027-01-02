# App Store identity and releases

## Identity (permanent, set by the owner on 1 January 2027)

| | |
|---|---|
| App Store name | AV Gen Remote |
| Name under the icon | AV Gen |
| Bundle identifier | `com.avgen.app` |
| SKU | `AVGEN-IOS-001` |
| Website | https://avgen.app |
| Platforms | iPhone and iPad, one app |
| Team | `QS3SZF6HDB`, automatic signing |

`scripts/check-app-identity.sh` checks the built app in CI and in every release. The store's name, SKU and website are only in App Store Connect.

**No second App ID.** The UI test target has the identifier `com.avgen.app.uitests`, because two targets can't share one. Signing for devices is switched off for it, so Xcode never registers it. UI tests therefore run in the simulator only.

## Capabilities and entitlements

Found from the architecture. **None is needed for the first version, and none is switched on.** There is no entitlements file.

| What the app uses | Needs a capability? | What it does need |
|---|---|---|
| Wi-Fi: Bonjour browsing and a TCP connection | no. The multicast entitlement is only for sending multicast or broadcast oneself | `NSLocalNetworkUsageDescription`, `NSBonjourServices`: set |
| Secure Enclave and Keychain, this app only | no. Keychain sharing would be for several apps | nothing |
| Camera, for the pairing code | no | `NSCameraUsageDescription`: comes with pairing |
| The name of the device | no. The person types it; we don't ask for Apple's device name entitlement (K2) | nothing |
| Face ID | not used: the owner decided against it (K47) | nothing |
| Bluetooth while the app is open (planned) | no. No background mode | `NSBluetoothAlwaysUsageDescription`, with that step |

If a step turns out to need one, it is written here and agreed first.

## Making a release

1. Everything is merged and CI is green on `main`.
2. Tag it: `git tag v1.0.0 && git push origin v1.0.0`.
3. The Release workflow checks that the tag is on `main` with every check passed, makes the archive and the IPA, and uploads. The IPA and the symbols are kept for 90 days. **Pushing the tag is the approval:** GitHub's approval step isn't in the current plan for private repositories.

From a Mac, without GitHub: `scripts/release.sh --upload 1.0.0`. Use `--ipa` to stop before the upload and `--unsigned` only to prove that it builds.

The version is the tag. The build number is the time in UTC, so it always grows, on any machine.

## By hand, once, by the owner

| Step | State |
|---|---|
| Register the App ID and the app in App Store Connect | done by the owner; Apple is processing it |
| Create an App Store Connect API key and store `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` as secrets of the GitHub environment `release` | done by the owner, 2 January 2027; not used yet. Automatic signing in CI makes certificates in Apple's cloud, for which the key may need the Admin role: to be confirmed with the first upload |
| Answer the encryption question | **answered by the owner, 2 January 2027:** nothing that needs an export document. The app uses only Apple's own encryption (TLS, CryptoKit). `ITSAppUsesNonExemptEncryption` is false in `App/Info.plist`, and CI checks it |
| Add internal testers in TestFlight | open: the owner only, for now |
| Privacy answers: no data collected, no tracking | open; the app's privacy manifest says the same |

## Proved and not proved

- **Proved:** the release version builds and archives, unsigned, with the right identity.
- **Not proved:** a signed archive, the IPA and the upload. They need the certificate or the key above.
- **App Store review** isn't possible yet: a reviewer needs something to connect to, and the Mac's side doesn't exist. TestFlight for internal testers doesn't need that review.
