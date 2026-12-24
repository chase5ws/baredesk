import Foundation

/// Critically damped: reaches its target without overshooting, and stays stable however late a frame is.
public struct Spring: Equatable, Sendable {
    public var value: Double
    public var target: Double
    private var velocity = 0.0

    public init(_ value: Double, target: Double? = nil) {
        self.value = value
        self.target = target ?? value
    }

    public var isSettled: Bool { value == target && velocity == 0 }

    public mutating func step(_ dt: Double, speed: Double, tolerance: Double) {
        guard !isSettled, dt > 0 else { return }
        let offset = value - target
        let push = velocity + speed * offset
        let decay = exp(-speed * dt)
        value = target + (offset + push * dt) * decay
        velocity = (velocity - push * speed * dt) * decay
        if abs(value - target) < tolerance, abs(velocity) < tolerance * speed { settle() }
    }

    public mutating func settle() {
        value = target
        velocity = 0
    }
}

public struct DockMetrics: Equatable, Sendable {
    public var spacing: Double
    public var sidePadding: Double
    public var separatorWidth: Double
    /// How far the magnification spreads on each side of the cursor, in icon slots.
    public var reach: Double

    public init(spacing: Double, sidePadding: Double, separatorWidth: Double, reach: Double = 2.6) {
        self.spacing = spacing
        self.sidePadding = sidePadding
        self.separatorWidth = separatorWidth
        self.reach = reach
    }

    /// The gap around each icon belongs to its slot, half on each side.
    var ends: Double { 2 * sidePadding - spacing }

    public func length(items: Int, separators: Int, icon: Double) -> Double {
        Double(items) * (icon + spacing) + Double(separators) * separatorWidth + ends
    }

    /// The largest whole icon size that keeps the Dock on screen even while it is magnified.
    public func fittedIcon(preferred: Double, items: Int, separators: Int, available: Double, zoom: Double) -> Double {
        guard items > 0 else { return preferred }
        let fixed = Double(separators) * separatorWidth + ends
        let slot = (available - fixed) / (Double(items) + zoom * reach)
        return max(16, min(preferred, (slot - spacing).rounded(.down)))
    }
}

public struct DockSlot: Equatable, Sendable {
    public let id: String
    public let isSeparator: Bool

    public init(id: String, isSeparator: Bool = false) {
        self.id = id
        self.isSeparator = isSeparator
    }
}

/// Where every Dock icon is while the Dock magnifies, grows, shrinks and reorders. Lengths are in points from the Dock's centre.
public struct DockMotion: Equatable, Sendable {
    public struct Placement: Equatable, Sendable {
        public var midX: Double
        public var minX: Double
        public var maxX: Double
        /// Size relative to a resting icon.
        public var scale: Double
        public var presence: Double
    }

    private struct Entry: Equatable, Sendable {
        let slot: DockSlot
        var presence: Spring
        var shift = Spring(0)
    }

    public let metrics: DockMetrics
    /// Extra size of the icon under the cursor: 0.5 makes it half as big again.
    public var zoom = 0.0
    private var entries: [Entry] = []
    private var icon = Spring(0)
    private var hover = Spring(0)
    private var cursor = Spring(0)

    public init(metrics: DockMetrics) { self.metrics = metrics }

    public var ids: [String] { entries.map(\.slot.id) }
    public var iconSide: Double { icon.value }
    public var isMagnified: Bool { zoom > 0 && (hover.value > 0 || hover.target > 0) }
    public var isSettled: Bool {
        icon.isSettled && hover.isSettled && cursor.isSettled && entries.allSatisfy { $0.presence.isSettled && $0.shift.isSettled }
    }

    /// Icons that leave stay, shrinking, until `step` drops them.
    public mutating func setSlots(_ slots: [DockSlot], icon side: Double, animated: Bool) {
        let animated = animated && !entries.isEmpty
        let before = restCentres
        var next = slots.map { slot in
            var entry = entries.first { $0.slot == slot } ?? Entry(slot: slot, presence: Spring(0))
            entry.presence.target = 1
            return entry
        }
        let kept = Set(slots.map(\.id))
        for (i, entry) in entries.enumerated() where !kept.contains(entry.slot.id) {
            var leaving = entry
            leaving.presence.target = 0
            let previous = i > 0 ? next.firstIndex { $0.slot.id == entries[i - 1].slot.id } : nil
            next.insert(leaving, at: previous.map { $0 + 1 } ?? 0)
        }
        entries = next
        icon.target = side
        if !animated {
            entries.removeAll { $0.presence.target == 0 }
            for i in entries.indices {
                entries[i].presence.settle()
                entries[i].shift = Spring(0)
            }
            icon.settle()
            return
        }
        let after = restCentres
        for i in entries.indices {
            let id = entries[i].slot.id
            guard let old = before[id], let new = after[id], abs(old - new) > 0.01 else { continue }
            entries[i].shift.value += old - new
        }
    }

    public mutating func setCursor(_ x: Double?) {
        guard let x else {
            hover.target = 0
            return
        }
        let half = restWidth / 2
        cursor.target = min(max(x, -half), half)
        // A Dock that is not magnified yet has nothing on screen to glide from.
        if hover.value < 0.02 { cursor.settle() }
        hover.target = 1
    }

    public mutating func step(_ dt: Double) {
        icon.step(dt, speed: 16, tolerance: 0.05)
        hover.step(dt, speed: 24, tolerance: 0.001)
        cursor.step(dt, speed: 90, tolerance: 0.05)
        for i in entries.indices {
            entries[i].presence.step(dt, speed: 17, tolerance: 0.002)
            entries[i].shift.step(dt, speed: 15, tolerance: 0.05)
        }
        entries.removeAll { $0.presence.target == 0 && $0.presence.isSettled }
    }

    public var restWidth: Double { entries.reduce(metrics.ends) { $0 + width($1) } }

    /// The widest one side of the Dock gets pushed out by the magnification.
    public static func overhang(icon: Double, zoom: Double, metrics: DockMetrics) -> Double {
        zoom * metrics.reach * (icon + metrics.spacing) / 2
    }

    public var bounds: (minX: Double, maxX: Double) {
        let half = restWidth / 2
        return (displaced(-half), displaced(half))
    }

    public var placements: [String: Placement] {
        var x = (metrics.ends - restWidth) / 2
        var result: [String: Placement] = [:]
        for entry in entries {
            let width = width(entry), shift = entry.shift.value
            let minX = displaced(x + shift), maxX = displaced(x + shift + width)
            x += width
            let presence = max(0, entry.presence.value)
            let magnification = width > 0.01 ? (maxX - minX) / width : 1
            result[entry.slot.id] = Placement(midX: (minX + maxX) / 2, minX: minX, maxX: maxX,
                                              scale: magnification * presence, presence: min(1, presence))
        }
        return result
    }

    public func id(at x: Double) -> String? {
        let placements = placements
        return entries.first { entry in
            guard entry.presence.target == 1, let place = placements[entry.slot.id] else { return false }
            return x >= place.minX && x < place.maxX
        }?.slot.id
    }

    private func width(_ entry: Entry) -> Double {
        max(0, entry.presence.value) * (entry.slot.isSeparator ? metrics.separatorWidth : icon.value + metrics.spacing)
    }

    private var restCentres: [String: Double] {
        var x = (metrics.ends - restWidth) / 2
        var result: [String: Double] = [:]
        for entry in entries {
            let width = width(entry)
            result[entry.slot.id] = x + width / 2
            x += width
        }
        return result
    }

    /// The size at each point follows a raised cosine around the cursor, and this is its integral: icons can neither overlap
    /// nor jump, and the point under the cursor stays there.
    private func displaced(_ x: Double) -> Double {
        let extra = zoom * hover.value
        let reach = metrics.reach * (icon.value + metrics.spacing)
        guard extra > 0, reach > 0 else { return x }
        let distance = x - cursor.value
        let clamped = min(max(distance, -reach), reach)
        return x + extra * (clamped / 2 + reach / (2 * .pi) * sin(.pi * clamped / reach))
    }
}
