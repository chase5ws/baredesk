import AppKit
import Combine
import ProperBarCore
import QuartzCore

enum DockItem: Identifiable, Equatable {
    case tile(Tile), separator, favorite(String), trash

    var id: String {
        switch self {
        case .tile(let tile): tile.id
        case .separator: "separator"
        case .favorite(let path): "f:" + path
        case .trash: "trash"
        }
    }

    var bounceID: String {
        if case .tile(let tile) = self { return tile.appID }
        return id
    }

    var title: String {
        switch self {
        case .tile(let tile): tile.title
        case .separator: ""
        case .favorite(let path): FileManager.default.displayName(atPath: path)
        case .trash: L("Trash")
        }
    }
}

struct DockContent: Equatable {
    var items: [DockItem]
    var icon: CGFloat
    var zoom: Double
}

struct DockSnapshot: Equatable {
    struct Place: Equatable {
        var midX: CGFloat
        var scale: CGFloat
        var lift: CGFloat
        var presence: Double
    }

    struct Label: Equatable {
        var text = ""
        var left: CGFloat = 0
        var bottom: CGFloat = 0
        var width: CGFloat = 0
        var opacity = 0.0
    }

    var places: [String: Place] = [:]
    var label = Label()
}

final class DockFrames: ObservableObject {
    @Published fileprivate(set) var snapshot = DockSnapshot()
}

final class DockFeedback: ObservableObject {
    @Published fileprivate(set) var pressed: String?
    @Published fileprivate(set) var isMagnified = false
}

/// Moves one Dock. Everything that moves goes through one display link, which is paused whenever nothing does.
final class DockStage: ObservableObject {
    struct Layout: Equatable {
        var panel = CGRect.zero
        var background = CGRect.zero
        /// The Dock at rest, and the widest it can get: what the background picture is drawn for.
        var centre: CGFloat = 0
        var fullWidth: CGFloat = 0
    }

    @Published private(set) var items: [DockItem] = []
    let frames = DockFrames()
    let feedback = DockFeedback()
    var onLayout: ((Layout) -> Void)?
    var pointer: () -> CGPoint = { Demo.pointer ?? NSEvent.mouseLocation }
    var isPressing: () -> Bool = { Demo.pointer == nil ? NSEvent.pressedMouseButtons & 1 == 1 : Demo.isPressing }

    private let screen: NSScreen
    private weak var view: NSView?
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?
    private var motion = DockMotion(metrics: SystemDockLook.metrics)
    private var payload: [String: DockItem] = [:]
    private var content = DockContent(items: [], icon: 0, zoom: 0)
    private var layout = Layout()
    private var label = DockSnapshot.Label()
    private var labelFade = Spring(0)
    private var labelID: String?
    private var hovered: String?
    private var isHovering = false
    private var subscriptions: Set<AnyCancellable> = []

    init(screen: NSScreen) {
        self.screen = screen
        LaunchBouncer.shared.$bounces.dropFirst().sink { [weak self] _ in self?.wake() }.store(in: &subscriptions)
    }

    func attach(to view: NSView) { self.view = view }

    func invalidate() {
        link?.invalidate()
        link = nil
        hover(nil)
    }

    var dockHeight: CGFloat { content.items.isEmpty ? 0 : content.icon + 2 * SystemDockLook.verticalPadding }
    var bottom: CGFloat { screen.visibleFrame.minY + SystemDockLook.screenGap + Demo.lift }

    /// Screen rectangle an icon fills once it is fully magnified, for the panels that open above it.
    func rect(_ id: String) -> CGRect {
        guard let place = frames.snapshot.places[id] else { return .zero }
        let side = content.icon * (1 + content.zoom)
        return CGRect(x: layout.panel.minX + place.midX - side / 2, y: bottom, width: side, height: SystemDockLook.verticalPadding + side)
    }

    func update(_ next: DockContent) {
        guard next != content else { return }
        let slotsChanged = next.items.map(\.id) != content.items.map(\.id) || next.icon != content.icon
        content = next
        for item in next.items { payload[item.id] = item }
        motion.zoom = next.zoom
        if slotsChanged {
            motion.setSlots(next.items.map { DockSlot(id: $0.id, isSeparator: $0 == .separator) }, icon: next.icon,
                            animated: !Motion.isReduced)
        }
        publishItems()
        render()
        wake()
    }

    func wake() {
        if link == nil {
            guard let view, view.window != nil else { return }
            let link = view.displayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            self.link = link
        }
        guard link?.isPaused == true || lastFrame == nil else { return }
        lastFrame = nil
        link?.isPaused = false
    }

    func relayout() { render() }

    func pointerMoved() -> Bool {
        let inside = contains(pointer())
        if inside || isHovering { wake() }
        return inside
    }

    func press(_ down: Bool) {
        feedback.pressed = down ? item(at: pointer()) : nil
        if down { wake() }
    }

    func clicked(_ item: DockItem) {
        if ThemeStore.shared.theme.clickBounce { LaunchBouncer.shared.hop(item.bounceID) }
    }

    private func publishItems() {
        let ids = motion.ids
        let next = ids.compactMap { payload[$0] }
        if payload.count != ids.count { payload = payload.filter { ids.contains($0.key) } }
        if next != items { items = next }
    }

    @objc private func tick(_ link: CADisplayLink) {
        let elapsed = lastFrame.map { link.targetTimestamp - $0 } ?? 1.0 / 60
        lastFrame = link.targetTimestamp
        let mouse = pointer()
        isHovering = contains(mouse)
        motion.setCursor(isHovering ? mouse.x - layout.centre : nil)
        motion.step(min(max(elapsed, 0), 0.05))
        hover(isHovering && !MenuTracking.isOpen ? item(at: mouse) : nil)
        if feedback.pressed != nil, !isPressing() { feedback.pressed = nil }
        labelFade.target = hovered != nil && hovered == labelID && !isJumping(hovered) ? 1 : 0
        labelFade.step(elapsed, speed: 26, tolerance: 0.01)
        if feedback.isMagnified != motion.isMagnified { feedback.isMagnified = motion.isMagnified }
        publishItems()
        render()
        guard isSettled, !(isHovering && isPressing()) else { return }
        link.isPaused = true
        lastFrame = nil
    }

    private var isSettled: Bool { motion.isSettled && labelFade.isSettled && LaunchBouncer.shared.bounces.ids.isEmpty }

    private func isJumping(_ id: String?) -> Bool {
        id.flatMap { payload[$0] }.map { LaunchBouncer.shared.bounces.ids.contains($0.bounceID) } ?? false
    }

    private func contains(_ mouse: CGPoint) -> Bool {
        guard dockHeight > 0, mouse.y >= bottom else { return false }
        let bounds = motion.bounds, x = mouse.x - layout.centre
        guard x >= bounds.minX, x < bounds.maxX else { return false }
        if mouse.y < bottom + dockHeight { return true }
        guard isHovering, let id = motion.id(at: x), let place = frames.snapshot.places[id] else { return false }
        return mouse.y < bottom + SystemDockLook.verticalPadding + content.icon * place.scale
    }

    private func item(at mouse: CGPoint) -> String? {
        guard contains(mouse), let id = motion.id(at: mouse.x - layout.centre), payload[id] != .separator else { return nil }
        return id
    }

    private func hover(_ id: String?) {
        guard id != hovered else { return }
        if let hovered, case .tile(let tile) = payload[hovered] { PreviewController.shared.hover(tile, rect: rect(hovered), inside: false) }
        hovered = id
        guard let id, let item = payload[id] else { return }
        var previewed = false
        if case .tile(let tile) = item {
            PreviewController.shared.hover(tile, rect: rect(id), inside: true)
            previewed = Prefs.shared.showPreviews && !tile.windows.isEmpty
        }
        labelID = previewed ? nil : id
        guard !previewed else { return }
        label.text = item.title
        label.width = DockLabel.width(item.title)
    }

    private func render() {
        let icon = content.icon, zoom = content.zoom
        let restWidth = max(CGFloat(motion.restWidth), content.items.isEmpty ? 0 : targetWidth)
        let overhang = CGFloat(DockMotion.overhang(icon: icon, zoom: zoom, metrics: motion.metrics))
        layout.fullWidth = restWidth + 2 * overhang
        // Whole points at rest, or every icon would sit between two pixels and look soft.
        layout.centre = (screen.frame.midX - targetWidth / 2).rounded(.down) + targetWidth / 2
        let bounds = motion.bounds
        var background = CGRect(x: layout.centre + bounds.minX, y: bottom, width: bounds.maxX - bounds.minX, height: dockHeight)
        if content.items.isEmpty && motion.ids.isEmpty { background.size = .zero }
        let resting = isSettled && !isHovering
        if resting {
            layout.panel = background
        } else {
            let half = layout.fullWidth / 2 + DockLabel.maxWidth / 2
            let height = SystemDockLook.verticalPadding + icon * (1 + zoom) * (1 + SystemDockLook.jump) + DockLabel.height + 12
            layout.panel = CGRect(x: layout.centre - half, y: bottom, width: 2 * half, height: height).integral
                .intersection(CGRect(x: screen.frame.minX, y: bottom, width: screen.frame.width, height: screen.frame.height))
        }
        background.origin.x -= layout.panel.minX
        background.origin.y = 0
        layout.background = background

        let origin = layout.centre - layout.panel.minX, now = Date(), bounces = LaunchBouncer.shared.bounces
        var snapshot = DockSnapshot()
        snapshot.places = motion.placements.reduce(into: [:]) { places, entry in
            let scale = icon > 0 ? entry.value.scale * motion.iconSide / icon : 0
            let height = payload[entry.key].map { bounces.height($0.bounceID, at: now) } ?? 0
            places[entry.key] = .init(midX: origin + entry.value.midX, scale: scale, lift: height * SystemDockLook.jump * icon * scale,
                                      presence: entry.value.presence)
        }
        if let labelID, let place = snapshot.places[labelID] {
            label.left = min(max(place.midX - label.width / 2, 4), max(4, layout.panel.width - label.width - 4))
            label.bottom = SystemDockLook.verticalPadding + icon * place.scale + 8
        }
        label.opacity = labelFade.value
        snapshot.label = label
        onLayout?(layout)
        if snapshot != frames.snapshot { frames.snapshot = snapshot }
    }

    private var targetWidth: CGFloat {
        let separators = content.items.filter { $0 == .separator }.count
        return motion.metrics.length(items: content.items.count - separators, separators: separators, icon: content.icon)
    }
}
