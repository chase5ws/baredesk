import AppKit
import ProperBarCore

/// Slides an app's window to the screen its icon was clicked on. Nothing runs outside a slide or the few seconds after a launch.
final class WindowFollower {
    static let shared = WindowFollower()

    private static let duration: TimeInterval = 0.3
    private static let patience: TimeInterval = 6
    private static let excluded = "com.chase5ws.ai-desk"

    // Its own queue: a slide must not hold up the clicks waiting on the tracker's.
    private let queue = DispatchQueue(label: "properbar.ax.follow", qos: .userInteractive)
    private let lock = NSLock()
    private var generation = 0
    private var sliding: CGWindowID?
    private var landed: (window: CGWindowID, at: Date)?

    static var isAvailable: Bool { Prefs.shared.followsClick && AXIsProcessTrusted() && NSScreen.screens.count > 1 }

    static var screens: [FollowScreen] {
        let areas = WindowFitter.shared.areas()
        return NSScreen.screens.map { screen in
            let bar = areas.first { $0.visible == screen.visibleFrame }?.bar
            let edge = Prefs.shared.mode == .systemDock ? .bottom : Prefs.shared.position
            let area = Prefs.shared.autoHide ? nil : bar.map { clearArea(visible: screen.visibleFrame, bar: $0, edge: edge) }
            return FollowScreen(id: screen.displayID, frame: screen.frame, visible: screen.visibleFrame, area: area ?? screen.visibleFrame)
        }
    }

    func isSliding(_ id: CGWindowID) -> Bool { locked { sliding == id } }

    /// A double click must not minimize the window it has just brought over.
    func hasJustLanded(_ id: CGWindowID) -> Bool { locked { landed.map { $0.window == id && Date().timeIntervalSince($0.at) < 0.6 } ?? false } }

    func cancel() { locked { generation += 1 } }

    func bring(_ window: WindowItem, appID: String, to target: CGDirectDisplayID) {
        start(appID) { [self] move in
            guard let element = element(window.id, pid: window.pid) else { return }
            slide(element, window.id, move, to: target)
        }
    }

    func waitForWindow(appID: String, on target: CGDirectDisplayID) {
        start(appID) { [self] move in
            let clicked = Date(), deadline = clicked + Self.patience
            var last: [CGWindowID: CGRect] = [:]
            while Date() < deadline, isCurrent(move.generation) {
                var frames: [(id: CGWindowID, element: AXUIElement, frame: CGRect)] = []
                for app in NSRunningApplication.runningApplications(withBundleIdentifier: appID) {
                    for element in windows(app.processIdentifier) {
                        guard element.string(kAXSubroleAttribute) == kAXStandardWindowSubrole, element.bool(kAXMinimizedAttribute) != true,
                              let id = element.windowID, let frame = frame(element, move) else { continue }
                        frames.append((id, element, frame))
                    }
                }
                if frames.contains(where: { screenHolding($0.frame, move.screens)?.id == target }) { return }
                // A press anywhere since the click may be the user taking hold of the window: it is theirs to place.
                if CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown) < Date().timeIntervalSince(clicked) { return }
                // An app often opens its window first and puts it back where it was a moment later.
                if let first = frames.first, last[first.id] == first.frame { return slide(first.element, first.id, move, to: target) }
                last = Dictionary(frames.map { ($0.id, $0.frame) }, uniquingKeysWith: { a, _ in a })
                usleep(80_000)
            }
        }
    }

    private struct Move {
        let generation: Int
        let screens: [FollowScreen]
        let primaryHeight: CGFloat
        let isReduced: Bool
    }

    private func start(_ appID: String, _ body: @escaping (Move) -> Void) {
        let generation = locked { () -> Int in
            self.generation += 1
            return self.generation
        }
        guard !appID.hasPrefix(Self.excluded) else { return }
        let move = Move(generation: generation, screens: Self.screens, primaryHeight: NSScreen.screens.first?.frame.maxY ?? 0,
                        isReduced: Motion.isReduced)
        queue.async { [self] in if isCurrent(generation) { body(move) } }
    }

    private func slide(_ element: AXUIElement, _ id: CGWindowID, _ move: Move, to target: CGDirectDisplayID) {
        guard waitUntilShown(element, id, move), let destination = move.screens.first(where: { $0.id == target }),
              var start = frame(element, move), screenHolding(start, move.screens)?.id != target, canMove(element, id, start, move) else { return }
        let source = screenHolding(start, move.screens) ?? destination
        let resizable = element.isSettable(kAXSizeAttribute)
        locked { sliding = id }
        defer { locked { sliding = nil } }

        var end = followedFrame(start, from: source.area, to: destination.area, canResize: resizable)
        if end.size != start.size {
            element.set(kAXSizeAttribute, end.size)
            guard let resized = frame(element, move) else { return }
            // The app may stop at its own smallest size.
            end = followedFrame(resized, from: source.area, to: destination.area, canResize: false)
            start = resized
        }
        let from = start.flippedY(primaryHeight: move.primaryHeight).origin, to = end.flippedY(primaryHeight: move.primaryHeight).origin
        let began = Date()
        var isMoving = move.isReduced
        while !move.isReduced {
            let elapsed = Date().timeIntervalSince(began)
            guard elapsed < Self.duration else { break }
            guard isCurrent(move.generation), !isGrabbed(element, move) else { return }
            element.set(kAXPositionAttribute, slidOrigin(from: from, to: to, progress: elapsed / Self.duration))
            if !isMoving, elapsed > 0.08 {
                guard element.point(kAXPositionAttribute) != from else { return }
                isMoving = true
            }
            let frame = 1.0 / 60
            usleep(UInt32((frame - Date().timeIntervalSince(began).truncatingRemainder(dividingBy: frame)) * 1_000_000))
        }
        guard isCurrent(move.generation), !isGrabbed(element, move) else { return }
        element.set(kAXPositionAttribute, to)
        locked { landed = (id, Date()) }
        DispatchQueue.main.async { AppState.shared.tracker.scheduleRefresh() }
    }

    private func waitUntilShown(_ element: AXUIElement, _ id: CGWindowID, _ move: Move) -> Bool {
        let deadline = Date() + 1.5
        while Date() < deadline {
            guard isCurrent(move.generation) else { return false }
            if element.bool(kAXMinimizedAttribute) != true, windowInfo(id)?[kCGWindowIsOnscreen as String] as? Bool == true { return true }
            usleep(30_000)
        }
        return false
    }

    private func canMove(_ element: AXUIElement, _ id: CGWindowID, _ frame: CGRect, _ move: Move) -> Bool {
        element.string(kAXSubroleAttribute) == kAXStandardWindowSubrole && element.bool("AXFullScreen") != true
            && element.bool(kAXModalAttribute) != true && element.isSettable(kAXPositionAttribute)
            && windowInfo(id)?[kCGWindowLayer as String] as? Int == 0
            && !isTiled(frame, in: move.screens)
    }

    private func windowInfo(_ id: CGWindowID) -> [String: Any]? {
        (CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]])?.first
    }

    private func isGrabbed(_ element: AXUIElement, _ move: Move) -> Bool {
        guard CGEventSource.buttonState(.combinedSessionState, button: .left), let frame = frame(element, move) else { return false }
        return frame.contains(NSEvent.mouseLocation)
    }

    private func windows(_ pid: pid_t) -> [AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        let windows = app.elements(kAXWindowsAttribute)
        windows.forEach { AXUIElementSetMessagingTimeout($0, 0.25) }
        return windows
    }

    private func element(_ id: CGWindowID, pid: pid_t) -> AXUIElement? { windows(pid).first { $0.windowID == id } }

    private func frame(_ element: AXUIElement, _ move: Move) -> CGRect? {
        guard let origin = element.point(kAXPositionAttribute), let size = element.size(kAXSizeAttribute) else { return nil }
        return CGRect(origin: origin, size: size).flippedY(primaryHeight: move.primaryHeight)
    }

    private func isCurrent(_ generation: Int) -> Bool { locked { self.generation == generation } }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}
