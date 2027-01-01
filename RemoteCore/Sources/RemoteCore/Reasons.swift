/// Why the Mac refused one command (handoff section 8.1).
public enum RefusalReason: String, CaseIterable, Sendable {
    case notAllowed = "not_allowed", unknownCommand = "unknown_command", badArguments = "bad_args", idReused = "id_reused", tooFast = "too_fast"
    case busy, expired, loading
    case agentWorking = "agent_working", takePlaying = "take_playing"
    case failed, changed, minimized = "minimised"
    case unknownID = "unknown_id", wrongKind = "wrong_kind", badValue = "bad_value", heldAtMac = "held_at_mac", heldByDevice = "held_by_device"
    case missingFile = "missing_file", endOfList = "end_of_list", unsaved, unsavedInShow = "unsaved_in_show"
    case ticketOver = "ticket_over", notReady = "not_ready", showOn = "show_on", showOff = "show_off", displayMissing = "display_missing"
    case noFaceKey = "no_face_key", noChallenge = "no_challenge", badSignature = "bad_signature"
    case locked, tooSoon = "too_soon", dailyLimit = "daily_limit", questionOver = "question_over", macOnly = "mac_only"
    case notRead = "not_read", hashMismatch = "hash_mismatch", messageOver = "message_over"
}

/// Why the Mac closed the connection (handoff section 8.2).
public enum GoodbyeReason: String, CaseIterable, Sendable {
    case version
    case badMessage = "bad_message", tooBig = "too_big", tooSlow = "too_slow"
    case codeOver = "code_over", badProof = "bad_proof", notAllowed = "not_allowed", noAnswer = "no_answer", devicesFull = "devices_full"
    case unknownDevice = "unknown_device", badSignature = "bad_signature", tooManyTries = "too_many_tries", tooManyConnected = "too_many_connected"
    case replaced, removed, off, closing
    case linkSlow = "link_slow", quiet

    /// Whether the app may connect again without being asked. After `badMessage` and `tooBig` once only.
    public var allowsRetryByItself: Bool {
        switch self {
        case .badMessage, .tooBig, .tooSlow, .tooManyTries, .linkSlow, .quiet: true
        case .version, .codeOver, .badProof, .notAllowed, .noAnswer, .devicesFull, .unknownDevice, .badSignature, .tooManyConnected,
             .replaced, .removed, .off, .closing: false
        }
    }
}
