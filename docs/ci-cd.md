# CI/CD (proposed)

Nothing is set up yet: there is no GitHub repository.

**On each pull request and on `main`** (image `xcode-27`, Xcode 27.2):
1. format check
2. the kit's own check: `make-vectors --check`
3. unit and integration tests on the Mac
4. build, warnings as errors in our own code
5. UI tests, iPhone and iPad
6. result bundles and screenshots kept for 14 days

**Release** (started by a tag `v*`, waits for the owner's approval): version from the tag, build number from the run, archive, IPA, upload to TestFlight, IPA and symbols kept for 90 days.

**Secrets**, in a protected GitHub environment and never in the repository: App Store Connect key (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`), and a distribution certificate if cloud signing doesn't work for this account. The key is written to the runner's temporary folder and deleted at the end.

**By hand, by the owner:** accept Apple's agreements, register the app's id, create the app in App Store Connect, create the API key, add internal testers, answer the encryption question.
