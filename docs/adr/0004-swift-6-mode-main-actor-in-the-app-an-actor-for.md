# 0004. Swift 6 mode; main actor in the app, an actor for the session

**Status:** proposed, 1 January 2027

**Context.** Callbacks come on a queue, screens live on the main actor.

**Decision.** Swift 6 language mode in our targets. Main actor by default in the app. `MacSession` is an actor; events arrive as an `AsyncStream`.

**Alternatives.** Swift 5 mode (finds races later). Locks (harder to check).

**Rationale.** The compiler finds the races.

**Consequences.** The kit's library stays in Swift 5 mode; only its value types cross over.

**References.** https://developer.apple.com/videos/play/wwdc2025/268/
