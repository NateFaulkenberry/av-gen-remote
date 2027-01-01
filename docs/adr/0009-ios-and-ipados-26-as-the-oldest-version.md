# 0009. iOS and iPadOS 26 as the oldest version

**Status:** accepted by the owner, 1 January 2027

**Context.** The kit's library builds for iOS 17. Both of the owner's devices, by their model numbers an iPhone 11 and an iPad Air (5th generation), are reported to run iOS 27.

**Decision.** iOS 26.0.

**Alternatives.** iOS 17 (old versions we can't test in CI, and two looks of the tab bar). iOS 27 only (shuts out people who haven't updated).

**Rationale.** One design of the system's bars; few versions to test.

**Consequences.** CI tests 27 only, so 26 is tested on this Mac before a release. Phones that stop at iOS 18 are left out.

**References.** Handoff §13; https://developer.apple.com/news/upcoming-requirements/
