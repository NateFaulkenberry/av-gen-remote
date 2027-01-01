# 0007. Swift Testing, XCTest for UI, a real stand-in

**Status:** proposed, 1 January 2027

**Context.** Tests must be steady and true to the contract.

**Decision.** As in `docs/testing-strategy.md`.

**Alternatives.** A mock server (a second opinion of the contract). UI tests in Swift Testing (reported launch fault in the 27.3 beta).

**Rationale.** The stand-in is the contract.

**Consequences.** A small Mac helper is needed for UI tests.

**References.** docs/testing-strategy.md; https://developer.apple.com/documentation/xcode/adding-tests-to-your-xcode-project
