import Foundation

/// How a meter moves (handoff section 6.5): up within 50 ms, down 22 dB a second. In dBFS; −60 to 0 is shown.
public struct Needle: Equatable, Sendable {
    private static let silence = -90.0, lowest = -60.0

    public private(set) var level = silence

    public init() {}

    public mutating func move(to new: Double, after time: Duration) {
        let goal = new.isFinite ? min(max(new, Self.silence), 0) : Self.silence, seconds = max(0, time / .seconds(1))
        level = goal > level ? level + (goal - level) * min(1, seconds / 0.05) : max(goal, level - 22 * seconds)
    }

    /// How much of the bar is filled, 0 to 1.
    public var part: Double { max(0, 1 - level / Self.lowest) }
}
