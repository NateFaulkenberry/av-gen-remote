# 0008. GitHub Actions on the xcode-27 image

**Status:** proposed, 1 January 2027

**Context.** The local Xcode is 27.3; the image has no 27.3 simulator.

**Decision.** Xcode 27.2 in CI, chosen by name. Release by tag; pushing the tag is the approval.

**Alternatives.** The image's default (changes without notice). `macos-26` (no Xcode 27).

**Rationale.** A fixed version gives the same result each time.

**Consequences.** The version is raised by hand. Code must build with both 27.2 and 27.3.

**References.** https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md; docs/ci-cd.md
