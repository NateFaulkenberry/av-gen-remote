# 0002. @Observable models, one-way flow

**Status:** proposed, 1 January 2027

**Context.** Screens must never show an old value as live.

**Decision.** One `AppModel` on the main actor, owned by the app. Values and the connection's state are published together. Screens send intents and draw what comes back.

**Alternatives.** A reducer library (a dependency, and more than this app needs). `ObservableObject` (redraws more than necessary).

**Rationale.** Apple's recommended way; no dependency.

**Consequences.** A command isn't shown as done before the Mac's answer, as §11 demands.

**References.** https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app
