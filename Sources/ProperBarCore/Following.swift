import CoreGraphics
import Foundation

public struct FollowScreen: Equatable, Sendable {
    public let id: CGDirectDisplayID
    public let frame: CGRect
    public let visible: CGRect
    /// What the menu bar and the Dock leave free.
    public let area: CGRect

    public init(id: CGDirectDisplayID, frame: CGRect, visible: CGRect, area: CGRect) {
        self.id = id
        self.frame = frame
        self.visible = visible
        self.area = area
    }
}

public enum FollowPlan: Equatable, Sendable {
    /// The app already has a window on the clicked screen.
    case stay(WindowItem)
    case bring(WindowItem)
    /// No window yet: the first one may open on another screen.
    case wait
}

/// `windows` come most recent first, on every screen.
public func followPlan(windows: [WindowItem], to target: CGDirectDisplayID, screens: [FollowScreen]) -> FollowPlan {
    func recent(_ windows: [WindowItem]) -> WindowItem? {
        windows.first { $0.isFocused && !$0.isMinimized } ?? windows.first { !$0.isMinimized } ?? windows.first
    }
    if let here = recent(windows.filter { screenHolding($0.frame, screens)?.id == target }) { return .stay(here) }
    return recent(windows).map(FollowPlan.bring) ?? .wait
}

/// The screen holding most of the window, nil when it is on none.
public func screenHolding(_ frame: CGRect, _ screens: [FollowScreen]) -> FollowScreen? {
    func overlap(_ screen: FollowScreen) -> CGFloat {
        let common = screen.frame.intersection(frame)
        return common.isNull ? 0 : common.width * common.height
    }
    return screens.max { overlap($0) < overlap($1) }.flatMap { overlap($0) > 0 ? $0 : nil }
}

public func clearArea(visible: CGRect, bar: CGRect, edge: BarPosition) -> CGRect {
    guard visible.intersects(bar) else { return visible }
    var area = visible
    switch edge {
    case .bottom:
        area.origin.y = bar.maxY
        area.size.height = visible.maxY - bar.maxY
    case .top: area.size.height = bar.minY - visible.minY
    case .left:
        area.origin.x = bar.maxX
        area.size.width = visible.maxX - bar.maxX
    case .right: area.size.width = bar.minX - visible.minX
    }
    return area.width > 0 && area.height > 0 ? area : visible
}

/// Keeps the share of free space on each side, so a window centred or in a corner stays centred or in that corner.
/// One too large to fit keeps its title bar, at the top left, on screen.
public func followedFrame(_ frame: CGRect, from source: CGRect, to area: CGRect, canResize: Bool) -> CGRect {
    var size = frame.size
    if canResize {
        size.width = min(size.width, area.width)
        size.height = min(size.height, area.height)
    }
    func share(_ offset: CGFloat, _ free: CGFloat) -> CGFloat { free > 1 ? min(max(offset / free, 0), 1) : 0.5 }
    let x = share(frame.minX - source.minX, source.width - frame.width)
    let y = share(frame.minY - source.minY, source.height - frame.height)
    let freeX = area.width - size.width, freeY = area.height - size.height
    return CGRect(x: (area.minX + max(0, freeX) * x).rounded(), y: (freeY < 0 ? area.minY + freeY : area.minY + freeY * y).rounded(),
                  width: size.width, height: size.height)
}

/// Halves and quarters, with or without the margins macOS leaves around tiles: they belong next to another window.
public func isTiled(_ frame: CGRect, in screens: [FollowScreen]) -> Bool {
    let tolerance: CGFloat = 12
    return screens.flatMap { [$0.frame, $0.visible, $0.area] }.contains { screen in
        let left = abs(frame.minX - screen.minX) <= tolerance, right = abs(frame.maxX - screen.maxX) <= tolerance
        let bottom = abs(frame.minY - screen.minY) <= tolerance, top = abs(frame.maxY - screen.maxY) <= tolerance
        let halfWidth = abs(frame.width - screen.width / 2) <= tolerance, halfHeight = abs(frame.height - screen.height / 2) <= tolerance
        let fillsWidth = left && right, fillsHeight = top && bottom
        return halfWidth && (left != right) && (fillsHeight || halfHeight && top != bottom) || fillsWidth && halfHeight && top != bottom
    }
}

/// Ease-out: quick to leave, soft to land.
public func slidOrigin(from start: CGPoint, to end: CGPoint, progress: Double) -> CGPoint {
    let left = 1 - min(max(progress, 0), 1)
    let eased = 1 - left * left * left
    return CGPoint(x: (start.x + (end.x - start.x) * eased).rounded(), y: (start.y + (end.y - start.y) * eased).rounded())
}
