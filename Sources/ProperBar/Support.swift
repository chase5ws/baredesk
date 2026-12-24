import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension NSScreen {
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }
}

extension NSWindow.Level {
    // Over every ordinary and floating window, but under the system's permission alerts: they open at the modal panel level,
    // and a bar at the Dock's level covers their buttons. Two below, so that `aboveBar` stays under them too.
    static let bar = NSWindow.Level(rawValue: NSWindow.Level.modalPanel.rawValue - 2)
    // Above the bar, below .popUpMenu: context menus opened over a preview or a popup must stay on top of it.
    static let aboveBar = NSWindow.Level(rawValue: bar.rawValue + 1)
}

extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }

    /// Converts between AX (top-left origin) and Cocoa (bottom-left origin) screen coordinates; it is its own inverse.
    func flippedY(primaryHeight: CGFloat) -> CGRect {
        CGRect(x: minX, y: primaryHeight - maxY, width: width, height: height)
    }
}

extension NSMenu {
    func popUpAtMouse() {
        popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
}

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, image: NSImage, _ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        self.image = image
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func fire() { handler() }
}

enum MenuTracking {
    private(set) static var isOpen = false

    static func install() {
        let center = NotificationCenter.default
        center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { _ in isOpen = true }
        center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { _ in isOpen = false }
    }
}

enum Icons {
    private static var cache: [String: NSImage] = [:]

    private static func cached(_ key: String, _ make: () -> NSImage?) -> NSImage? {
        if let image = cache[key] { return image }
        let image = make()
        cache[key] = image
        return image
    }

    static func file(_ path: String) -> NSImage {
        cached(path) { NSWorkspace.shared.icon(forFile: path) }!
    }

    static func app(_ url: URL?, pid: pid_t? = nil) -> NSImage {
        if let url { return file(url.path) }
        if let pid, let icon = NSRunningApplication(processIdentifier: pid)?.icon { return icon }
        return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil) ?? NSImage()
    }

    private static var bitmaps: [String: CGImage] = [:]

    /// The sharpest representation of the icon, drawn at exactly this many pixels. Keeps the resting and the magnified size.
    static func bitmap(_ key: String, _ image: NSImage, pixels: Int) -> CGImage? {
        guard pixels > 0, pixels <= 1024 else { return nil }
        let key = "\(key)|\(pixels)"
        if let known = bitmaps[key] { return known }
        guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.displayP3)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.interpolationQuality = .high
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        guard let drawn = context.makeImage() else { return nil }
        if bitmaps.count > 400 { bitmaps = [:] }
        bitmaps[key] = drawn
        return drawn
    }

    static func image(_ path: String) -> NSImage? {
        guard !path.isEmpty else { return nil }
        return cached("image:" + path) { NSImage(contentsOfFile: path) }
    }

    // Not cached: folder menus list up to 300 files per level, and NSWorkspace keeps its own icon cache.
    static func menu(_ path: String) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }
}

enum Chrome {
    static func floatingPanel<Panel: NSPanel>(_ type: Panel.Type, behavior: NSWindow.CollectionBehavior,
                                              defer deferred: Bool = false) -> Panel {
        let panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: deferred)
        panel.level = .aboveBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = behavior
        return panel
    }

    static func wrap(_ content: NSView, cornerRadius: CGFloat) -> NSView {
        content.autoresizingMask = [.width, .height]
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.contentView = content
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.masksToBounds = true
        content.frame = effect.bounds
        effect.addSubview(content)
        return effect
    }
}

enum Motion {
    static let hover = Animation.easeOut(duration: 0.12)
    static let state = Animation.easeOut(duration: 0.16)
    static let layout = Animation.easeOut(duration: 0.18)

    static var isReduced: Bool { Demo.reducesMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}

final class MotionSetting: ObservableObject {
    static let shared = MotionSetting()
    @Published private(set) var isReduced = Motion.isReduced

    private init() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil,
                                                          queue: .main) { [weak self] _ in self?.isReduced = Motion.isReduced }
    }
}

extension NSWindow {
    func fade(to alpha: CGFloat, duration: TimeInterval, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = alpha
        }, completionHandler: completion)
    }
}

struct GlobalFrameReader: ViewModifier {
    @Binding var frame: CGRect
    var enabled = true

    func body(content: Content) -> some View {
        content.background {
            if enabled {
                GeometryReader { geo in
                    Color.clear
                        .onAppear { frame = geo.frame(in: .global) }
                        .onChange(of: geo.frame(in: .global)) { _, new in frame = new }
                }
            }
        }
    }
}

struct HoverHighlight: ViewModifier {
    var active = false
    var radius: CGFloat = 7
    var enabled = true
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.primary.opacity(active ? 0.14 : hovering && enabled ? 0.08 : 0)))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .animation(Motion.hover, value: hovering)
            .animation(Motion.state, value: active)
    }
}

struct BarPopup<Panel: View>: ViewModifier {
    let id: String
    let key: Bool
    let panel: () -> Panel
    @ObservedObject private var prefs = Prefs.shared
    @EnvironmentObject private var bar: BarContext
    @State private var frame = CGRect.zero

    func body(content: Content) -> some View {
        content
            .hoverHighlight(radius: CGFloat(prefs.tileRadius), enabled: prefs.hoverHighlight)
            .globalFrame($frame)
            .onTapGesture(perform: open)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open() }
            .onReceive(NotificationCenter.default.publisher(for: .demoPanel)) { note in
                if bar.isPrimary, note.object as? String == id { open() }
            }
    }

    private func open() {
        PanelPresenter.shared.toggle(id, anchor: bar.screenRect(frame), key: key, content: panel)
    }
}

extension View {
    func globalFrame(_ frame: Binding<CGRect>, enabled: Bool = true) -> some View {
        modifier(GlobalFrameReader(frame: frame, enabled: enabled))
    }
    func hoverHighlight(active: Bool = false, radius: CGFloat = 7, enabled: Bool = true) -> some View {
        modifier(HoverHighlight(active: active, radius: radius, enabled: enabled))
    }
    func barPopup<Panel: View>(_ id: String, key: Bool = false, @ViewBuilder _ panel: @escaping () -> Panel) -> some View {
        modifier(BarPopup(id: id, key: key, panel: panel))
    }
}

extension Array where Element: Equatable {
    mutating func appendUnique(contentsOf items: [Element]) {
        for item in items where !contains(item) { append(item) }
    }
}

func popupFrame(size: CGSize, anchor: CGRect) -> CGRect {
    let gap: CGFloat = 8
    let screen = (NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
    var origin: CGPoint
    switch Prefs.shared.position {
    case .bottom: origin = CGPoint(x: anchor.midX - size.width / 2, y: anchor.maxY + gap)
    case .top: origin = CGPoint(x: anchor.midX - size.width / 2, y: anchor.minY - gap - size.height)
    case .left: origin = CGPoint(x: anchor.maxX + gap, y: anchor.midY - size.height / 2)
    case .right: origin = CGPoint(x: anchor.minX - gap - size.width, y: anchor.midY - size.height / 2)
    }
    origin.x = min(max(origin.x, screen.minX + gap), screen.maxX - size.width - gap)
    origin.y = min(max(origin.y, screen.minY + gap), screen.maxY - size.height - gap)
    return CGRect(origin: origin, size: size)
}

func loadFileURLs(_ providers: [NSItemProvider], _ done: @escaping ([URL]) -> Void) {
    let group = DispatchGroup()
    let lock = NSLock()
    var urls: [URL] = []
    for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
        group.enter()
        _ = provider.loadObject(ofClass: NSURL.self) { object, _ in
            if let url = object as? URL {
                lock.lock()
                urls.append(url)
                lock.unlock()
            }
            group.leave()
        }
    }
    group.notify(queue: .main) {
        if !urls.isEmpty { done(urls) }
    }
}
