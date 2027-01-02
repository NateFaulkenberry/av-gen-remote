import RemoteContract

/// What the Mac says before a show can start: what is ready, what isn't, and a ticket for a short time (handoff section 7.5).
public struct ShowCheck: Equatable, Sendable {
    public enum What: String, Sendable { case project, display, sound, agent, renders, microphone, window }
    public enum State: String, Sendable { case ok, info, warning, blocker }
    public struct Line: Equatable, Sendable {
        /// Nil for a check that a newer Mac has. Its words are shown all the same.
        public let what: What?, state: State, say: String, name: String?
    }

    public let ticket: String, isReady: Bool, goodFor: Duration
    public let lines: [Line]
    /// The show would listen to an input although it could play the song.
    public let offersSong: Bool
    public let isUnsaved: Bool, canSave: Bool

    init?(_ data: JSON?) {
        guard let ticket = data?["ticket"]?.string, let isReady = data?["ready"]?.bool, let ends = data?["ends_ms"]?.int else { return nil }
        self.ticket = ticket
        self.isReady = isReady
        goodFor = .milliseconds(max(0, ends))
        lines = (data?["checks"]?.array ?? []).compactMap { one in
            one["say"]?.string.map { say in
                // A state that isn't known is no reason to look ready.
                Line(what: one["what"]?.string.flatMap(What.init), state: one["state"]?.string.flatMap(State.init) ?? .warning, say: say, name: one["name"]?.string)
            }
        }
        offersSong = data?["sound"]?.string == "input" && data?["can_use_song"]?.bool == true
        isUnsaved = data?["unsaved"]?.bool ?? false
        canSave = data?["can_save"]?.bool ?? false
    }
}
