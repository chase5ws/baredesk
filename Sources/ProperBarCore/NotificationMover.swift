import AppKit
import ApplicationServices

/// Moves macOS notifications to a chosen display. CrewDeck compiles this file on its own, so keep it free of other sources.
public final class NotificationMover {
    public static let auto = "auto"
    public static let active = "active"
    static let bundleID = "com.apple.notificationcenterui"

    public var display: String?
    var onMove: (String, AXError) -> Void
    public var isDark: (NSScreen) -> Bool = { _ in false }
    private var seen: Set<String>?
    private var observer: AXObserver?
    private var observedPid: pid_t = 0
    private var timer: Timer?

    public init(display: String?, onMove: @escaping (String, AXError) -> Void = { _, _ in }) {
        self.display = display
        self.onMove = onMove
    }

    public static func origin(window: CGSize, target: CGRect) -> CGPoint {
        CGPoint(x: target.maxX - window.width, y: target.minY)
    }

    public static func pick(_ display: String?, names: [String]) -> Int? {
        guard let display, names.count > 1 else { return nil }
        if display == auto { return 1 }
        guard let i = names.firstIndex(of: display), i > 0 else { return nil }
        return i
    }

    public static func inUse(pointer: CGPoint, screens: [CGRect], dark: Set<Int>) -> Int? {
        let lit = screens.indices.filter { !dark.contains($0) }
        return lit.first { screens[$0].contains(pointer) } ?? lit.first ?? screens.indices.first
    }

    // New notifications go to the display in use; ones already showing stay put so they can be clicked.
    public static func follow(ids: Set<String>, seen: Set<String>?, now: Int?, inUse: Int?, dark: Set<Int>) -> Int? {
        guard let now, let seen, !dark.contains(now), !ids.isEmpty, ids.isSubset(of: seen) else { return inUse }
        return now
    }

    static func bounds(_ screen: NSScreen) -> CGRect? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID).map { CGDisplayBounds($0) }
    }

    public func start(interval: TimeInterval = 0.5) {
        guard timer == nil else { return }
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.sweep() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        sweep()
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        if let observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes) }
        observer = nil
        observedPid = 0
        seen = nil
    }

    func sweep() {
        let screens = NSScreen.screens
        let areas = screens.map { Self.bounds($0) ?? .null }
        let fixed = Self.pick(display, names: screens.map(\.localizedName))
        let follows = display == Self.active && screens.count > 1
        guard AXIsProcessTrusted(), fixed != nil || follows,
              let center = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).first else { return }
        let app = AXUIElementCreateApplication(center.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 1)
        if observedPid != center.processIdentifier { observe(app, center.processIdentifier) }
        for window in Self.value(app, kAXWindowsAttribute) as? [AXUIElement] ?? [] {
            guard Self.value(window, kAXSubroleAttribute) as? String == "AXSystemDialog",
                  let p = Self.value(window, kAXPositionAttribute), let s = Self.value(window, kAXSizeAttribute) else { continue }
            var now = CGPoint.zero, size = CGSize.zero
            guard AXValueGetValue(p as! AXValue, .cgPoint, &now), AXValueGetValue(s as! AXValue, .cgSize, &size) else { continue }
            var target = fixed
            if follows {
                let dark = Set(screens.indices.filter { isDark(screens[$0]) })
                let ids = Self.notifications(in: window)
                let middle = CGPoint(x: now.x + size.width / 2, y: now.y + size.height / 2)
                target = Self.follow(ids: ids, seen: seen, now: areas.firstIndex { $0.contains(middle) },
                                     inUse: Self.inUse(pointer: CGEvent(source: nil)?.location ?? .zero, screens: areas, dark: dark), dark: dark)
                seen = ids
            }
            guard let i = target, !areas[i].isNull else { continue }
            var to = Self.origin(window: size, target: areas[i])
            guard abs(now.x - to.x) >= 1 || abs(now.y - to.y) >= 1, let v = AXValueCreate(.cgPoint, &to) else { continue }
            onMove(screens[i].localizedName, AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, v))
        }
    }

    // Identifiers only, never the text.
    private static func notifications(in e: AXUIElement, depth: Int = 0) -> Set<String> {
        if let kind = value(e, kAXSubroleAttribute) as? String, kind.hasPrefix("AXNotificationCenter") {
            return [value(e, "AXIdentifier") as? String ?? "\(CFHash(e))"]
        }
        guard depth < 8, let children = value(e, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
        return children.reduce(into: []) { $0.formUnion(notifications(in: $1, depth: depth + 1)) }
    }

    private func observe(_ app: AXUIElement, _ pid: pid_t) {
        if let old = observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(old), .commonModes) }
        observer = nil
        observedPid = 0
        var made: AXObserver?
        let callback: AXObserverCallback = { _, _, _, context in
            guard let context else { return }
            Unmanaged<NotificationMover>.fromOpaque(context).takeUnretainedValue().sweep()
        }
        guard AXObserverCreate(pid, callback, &made) == .success, let made else { return }
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard AXObserverAddNotification(made, app, kAXWindowCreatedNotification as CFString, me) == .success else { return }
        AXObserverAddNotification(made, app, kAXLayoutChangedNotification as CFString, me)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(made), .commonModes)
        observer = made
        observedPid = pid
    }

    deinit { stop() }

    private static func value(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
    }
}
