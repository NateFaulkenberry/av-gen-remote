# CI/CD

**On each pull request and on `main`** (`.github/workflows/ci.yml`, image `xcode-27`, Xcode 27.2):

| Job | What |
|---|---|
| Secret scan | gitleaks on all files, and on the new commits of a pull request. Only the kit's six named test files are allowed |
| Format, kit and core tests | SwiftFormat; the kit's vectors and test client; the tests of `RemoteCore` |
| App on an iPhone and an iPad | UI tests in the simulator; the app's identity; no test keys in the app. Warnings are errors |
| Release archive, unsigned | the App Store version builds |

Results are kept for 14 days.

**Release** (`.github/workflows/release.yml`): a tag `v1.2.3` on `main`. See `docs/app-store.md`. Not run yet.

**Secrets** are only in the GitHub environment `release`, never in the repository. The key is written to the runner's temporary folder and deleted after use.

On a Mac: `scripts/check-kit.sh`, `scripts/scan-secrets.sh`, `swiftformat .`, `swift test --package-path RemoteCore`.
