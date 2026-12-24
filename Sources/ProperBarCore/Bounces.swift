import Foundation

/// Which Dock icons are jumping, because their app is starting or wants attention or because they were clicked, and how high.
public struct Bounces: Equatable, Sendable {
    public static let period: TimeInterval = 0.7
    public static let limit: TimeInterval = 14
    public static let hopPeriod: TimeInterval = 0.55
    /// Same gravity as a launch jump: height grows with the square of the time spent in the air.
    public static let hopPeak = (hopPeriod / period) * (hopPeriod / period)

    private struct Run: Equatable, Sendable {
        let start: Date
        var stop: Date
        let period: TimeInterval
        let peak: Double

        func height(at now: Date) -> Double {
            guard now >= start, now < stop else { return 0 }
            let phase = (now.timeIntervalSince(start) / period).truncatingRemainder(dividingBy: 1)
            return peak * 4 * phase * (1 - phase)
        }
    }

    private var runs: [String: Run] = [:]
    private var hops: [String: Run] = [:]

    public init() {}

    public mutating func begin(_ id: String, at now: Date) {
        if let run = runs[id], now < run.stop { return }
        let start = max(now, hops[id]?.stop ?? now)
        runs[id] = Run(start: start, stop: start + Self.limit, period: Self.period, peak: 1)
    }

    public mutating func hop(_ id: String, at now: Date) {
        guard !isBouncing(id, at: now) else { return }
        hops[id] = Run(start: now, stop: now + Self.hopPeriod, period: Self.hopPeriod, peak: Self.hopPeak)
    }

    /// Lets the current jump land instead of freezing the icon in the air.
    public mutating func end(_ id: String, at now: Date) {
        guard var run = runs[id], now < run.stop else { return }
        let jumps = max(1, (now.timeIntervalSince(run.start) / run.period).rounded(.up))
        run.stop = min(run.stop, run.start + jumps * run.period)
        runs[id] = run
    }

    public mutating func prune(at now: Date) {
        runs = runs.filter { now < $0.value.stop }
        hops = hops.filter { now < $0.value.stop }
    }

    public func isBouncing(_ id: String, at now: Date) -> Bool {
        [runs[id], hops[id]].contains { $0.map { now < $0.stop } ?? false }
    }

    public var ids: Set<String> { Set(runs.keys).union(hops.keys) }
    public var nextStop: Date? { (runs.values.map(\.stop) + hops.values.map(\.stop)).min() }

    /// 0 on the Dock, 1 at the top of a launch jump.
    public func height(_ id: String, at now: Date) -> Double {
        max(runs[id]?.height(at: now) ?? 0, hops[id]?.height(at: now) ?? 0)
    }
}
