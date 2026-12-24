import AppKit
import Combine
import SwiftUI

final class BarPanel: NSPanel {
    var onPress: ((Bool) -> Void)?

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown where !event.modifierFlags.contains(.control): onPress?(true)
        case .leftMouseUp: onPress?(false)
        default: break
        }
        super.sendEvent(event)
    }
}

// The bar's app is never active, so AppKit never resets the cursor over it: a resize cursor picked up on the edge of
// a window above the bar would stick.
private final class ArrowCursor: NSResponder {
    // Private WindowServer switch: NSCursor.set() from an app that is not frontmost is ignored without it.
    static let allowInBackground: Void = {
        typealias Connection = @convention(c) () -> Int32
        typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
        let handle = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY)
        guard let main = dlsym(handle, "_CGSDefaultConnection"), let set = dlsym(handle, "CGSSetConnectionProperty") else { return }
        let connection = unsafeBitCast(main, to: Connection.self)()
        _ = unsafeBitCast(set, to: SetProperty.self)(connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
    }()

    // The magnified Dock's window is larger than the Dock: over the clear part, the cursor belongs to what is behind.
    var isOverBar: () -> Bool = { true }

    override func mouseEntered(with event: NSEvent) { if isOverBar() { NSCursor.arrow.set() } }
    override func mouseMoved(with event: NSEvent) { if isOverBar() { NSCursor.arrow.set() } }
    override func mouseExited(with event: NSEvent) { _ = isOverBar() }
}

final class BarContext: ObservableObject {
    weak var panel: NSPanel?
    @Published var isPrimary: Bool
    let screenID: CGDirectDisplayID
    let stage: DockStage?

    init(panel: NSPanel, isPrimary: Bool, screenID: CGDirectDisplayID, stage: DockStage?) {
        self.panel = panel
        self.isPrimary = isPrimary
        self.screenID = screenID
        self.stage = stage
    }

    func screenRect(_ global: CGRect) -> CGRect {
        guard let frame = panel?.frame else { return .zero }
        return CGRect(x: frame.minX + global.minX, y: frame.maxY - global.maxY, width: global.width, height: global.height)
    }
}

final class BarController {
    let screen: NSScreen
    private let panel: BarPanel
    private let cursor: ArrowCursor = {
        ArrowCursor.allowInBackground
        return ArrowCursor()
    }()
    private var shown = true
    private let stage: DockStage?
    private let shadow: DockShadow?
    private var dock = DockStage.Layout()
    private var systemDock: Bool { stage != nil }
    private var lastInside = Date()
    private var timer: Timer?
    private var useObserver: AnyCancellable?

    init(screen: NSScreen, showsAllWindows: Bool) {
        self.screen = screen
        let behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let systemDock = Prefs.shared.mode == .systemDock
        stage = systemDock ? DockStage(screen: screen) : nil
        shadow = systemDock ? DockShadow(behavior: behavior) : nil
        panel = BarPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .bar
        panel.collectionBehavior = behavior
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false

        let context = BarContext(panel: panel, isPrimary: ActiveScreen.shared.isPrimary(screen) || Prefs.shared.screenMode == .single,
                                 screenID: screen.displayID, stage: stage)
        let root = BarView(screenID: screen.displayID, showsAllWindows: showsAllWindows)
            .environmentObject(context)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        host.addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                                            owner: cursor))
        if let stage {
            // Siblings rather than nested: the glass clips its content, and a jumping icon leaves the Dock's shape.
            let container = NSView()
            let backdrop = DockBackdrop()
            host.autoresizingMask = [.width, .height]
            container.addSubview(backdrop)
            container.addSubview(host)
            panel.contentView = container
            panel.onPress = { [weak stage] in stage?.press($0) }
            cursor.isOverBar = { [weak stage] in stage?.pointerMoved() ?? false }
            stage.attach(to: container)
            if Demo.isOn { Demo.dock = (stage, panel) }
            stage.onLayout = { [weak self, weak backdrop] in self?.place($0, backdrop) }
        } else {
            panel.contentView = Chrome.wrap(host, cornerRadius: 0)
        }
        // `objectWillChange` fires before the values: read them on the next turn.
        useObserver = ActiveScreen.shared.objectWillChange.merge(with: Prefs.shared.objectWillChange).receive(on: RunLoop.main).sink { [weak context] in
            let next = ActiveScreen.shared.isPrimary(screen) || Prefs.shared.screenMode == .single
            if let context, context.isPrimary != next { context.isPrimary = next }
        }
        layout()
        if !systemDock { panel.orderFrontRegardless() }
    }

    private func place(_ next: DockStage.Layout, _ backdrop: DockBackdrop?) {
        guard next != dock else { return }
        let moved = next.panel != dock.panel
        dock = next
        if moved { panel.setFrame(next.panel, display: false) }
        backdrop?.place(next)
        shadow?.place(next)
        let visible = next.background.width > 0 && shown
        guard visible != panel.isVisible else { return }
        for window in [shadow?.panel, panel] { visible ? window?.orderFrontRegardless() : window?.orderOut(nil) }
    }

    func layout() {
        if let stage { stage.relayout() } else { panel.setFrame(targetFrame(), display: true) }
        guard Prefs.shared.autoHide else {
            timer?.invalidate()
            timer = nil
            setShown(true)
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func close() {
        timer?.invalidate()
        stage?.invalidate()
        shadow?.panel.orderOut(nil)
        panel.orderOut(nil)
    }

    var reservedArea: WindowFitter.Area {
        WindowFitter.Area(visible: screen.visibleFrame, bar: stage.map {
            CGRect(x: screen.frame.minX, y: $0.bottom, width: screen.frame.width, height: $0.dockHeight)
        } ?? targetFrame())
    }

    private func targetFrame() -> CGRect {
        let prefs = Prefs.shared
        let full = screen.frame, visible = screen.visibleFrame
        let thickness = prefs.barThickness
        switch prefs.position {
        case .bottom: return CGRect(x: full.minX, y: visible.minY, width: full.width, height: thickness)
        case .top: return CGRect(x: full.minX, y: visible.maxY - thickness, width: full.width, height: thickness)
        case .left: return CGRect(x: visible.minX, y: visible.minY, width: thickness, height: visible.height)
        case .right: return CGRect(x: visible.maxX - thickness, y: visible.minY, width: thickness, height: visible.height)
        }
    }

    private func tick() {
        let mouse = NSEvent.mouseLocation
        let inside = panel.frame.insetBy(dx: -4, dy: -4).contains(mouse)
            || PreviewController.shared.isVisible || PanelPresenter.shared.isVisible || MenuTracking.isOpen
        if inside { lastInside = Date() }
        if !shown, touchesEdge(mouse) {
            setShown(true)
        } else if shown, !inside, Date().timeIntervalSince(lastInside) > 0.7 {
            setShown(false)
        }
    }

    private func touchesEdge(_ mouse: CGPoint) -> Bool {
        let frame = screen.frame
        guard frame.insetBy(dx: -1, dy: -1).contains(mouse) else { return false }
        switch Prefs.shared.position {
        case .bottom: return mouse.y <= frame.minY + 2
        case .top: return mouse.y >= frame.maxY - 2
        case .left: return mouse.x <= frame.minX + 2
        case .right: return mouse.x >= frame.maxX - 2
        }
    }

    private func setShown(_ value: Bool) {
        guard value != shown else { return }
        shown = value
        guard systemDock else {
            panel.ignoresMouseEvents = !value
            panel.fade(to: value ? 1 : 0, duration: 0.18)
            return
        }
        // Setting ignoresMouseEvents, even to false, makes the clear part of a magnified Dock's window catch clicks for good.
        if value { stage?.wake() }
        for window in [shadow?.panel, panel] {
            guard let window, dock.background.width > 0 else { continue }
            if value { window.orderFrontRegardless() }
            window.fade(to: value ? 1 : 0, duration: 0.18) { [weak self, weak window] in
                if self?.shown == false { window?.orderOut(nil) }
            }
        }
    }
}
