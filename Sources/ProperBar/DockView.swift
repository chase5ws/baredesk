import AppKit
import ProperBarCore
import SwiftUI

enum SystemDockLook {
    static let spacing: CGFloat = 4
    static let sidePadding: CGFloat = 9
    static let verticalPadding: CGFloat = 9
    static let separatorWidth: CGFloat = 25
    static let screenGap: CGFloat = 5
    static let cornerRadius: CGFloat = 26
    static let jump: CGFloat = 0.6
    static let maxZoom = 1.0

    static let iconSide: CGFloat = {
        let size = CFPreferencesCopyAppValue("tilesize" as CFString, "com.apple.dock" as CFString) as? Double
        return CGFloat(min(max(size ?? 64, 24), 128))
    }()

    static let metrics = DockMetrics(spacing: spacing, sidePadding: sidePadding, separatorWidth: separatorWidth)
}

struct DockView: View {
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var themes = ThemeStore.shared
    @ObservedObject private var accessibility = MotionSetting.shared
    @EnvironmentObject private var bar: BarContext
    @ObservedObject var stage: DockStage
    let content: ScreenContent
    let screenWidth: CGFloat

    var body: some View {
        let wanted = wanted
        let tiles = tiles(stage.items)
        ZStack(alignment: .bottomLeading) {
            ForEach(stage.items) { item in
                DockSlotView(frames: stage.frames, item: item, icon: wanted.icon) { view(item, siblings: tiles, icon: wanted.icon) }
            }
            DockLabel(frames: stage.frames)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .onChange(of: wanted, initial: true) { _, wanted in stage.update(wanted) }
    }

    @ViewBuilder private func view(_ item: DockItem, siblings: [Tile], icon: CGFloat) -> some View {
        switch item {
        case .tile(let tile): TileView(tile: tile, siblings: siblings, dockIcon: icon, stage: stage)
        case .separator:
            Rectangle().fill(Color.primary.opacity(0.22)).frame(width: 1, height: icon * 0.8)
                .frame(width: SystemDockLook.separatorWidth - SystemDockLook.spacing, height: icon)
                .contentShape(DockHitArea())
                .contextMenu { BarMenu() }
        case .favorite(let path): FavoriteItem(path: path, dockIcon: icon, stage: stage)
        case .trash: TrashItem(icon: icon, stage: stage)
        }
    }

    private var wanted: DockContent {
        var items = orderedTiles.map(DockItem.tile)
        if bar.isPrimary {
            items.append(.separator)
            if prefs.showFavorites { items += prefs.favorites.map(DockItem.favorite) }
            items.append(.trash)
        }
        let zoom = accessibility.isReduced ? 0 : themes.theme.magnify * SystemDockLook.maxZoom
        let separators = bar.isPrimary ? 1 : 0
        let icon = SystemDockLook.metrics.fittedIcon(preferred: SystemDockLook.iconSide, items: items.count - separators, separators: separators,
                                                     available: screenWidth - 20, zoom: zoom)
        return DockContent(items: items, icon: icon, zoom: zoom)
    }

    private func tiles(_ items: [DockItem]) -> [Tile] {
        items.compactMap { if case .tile(let tile) = $0 { tile } else { nil } }
    }

    private var orderedTiles: [Tile] {
        let tiles = makeTiles(apps: content.apps, pinned: content.pinned, grouping: .always, order: prefs.order,
                              manualOrder: prefs.manualOrder, capacity: .max)
        return tiles.filter { $0.appID == "com.apple.finder" } + tiles.filter { $0.appID != "com.apple.finder" }
    }
}

/// The one view that follows the display link: what is inside is only moved, never drawn again.
struct DockSlotView<Content: View>: View {
    @ObservedObject var frames: DockFrames
    let item: DockItem
    let icon: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let place = frames.snapshot.places[item.id] ?? .init(midX: 0, scale: 0, lift: 0, presence: 0)
        let isSeparator = item == .separator
        let width = isSeparator ? SystemDockLook.separatorWidth - SystemDockLook.spacing : icon
        // One container per icon: without it, SwiftUI rebuilds the list of all of them on every frame.
        ZStack(alignment: .bottomLeading) {
            if case .tile(let tile) = item { DockIndicator(tile: tile, icon: icon).offset(x: place.midX - icon / 2) }
            content
                .frame(width: width, height: icon)
                .modifier(DockTransform(scale: isSeparator ? 1 : place.scale, midX: place.midX, lift: place.lift))
                .opacity(place.presence)
        }
    }
}

struct DockTransform: GeometryEffect {
    let scale: CGFloat
    let midX: CGFloat
    let lift: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: midX - size.width * scale / 2,
                                              ty: size.height * (1 - scale) - SystemDockLook.verticalPadding - lift))
    }
}

struct DockIndicator: View {
    let tile: Tile
    let icon: CGFloat
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        let shown = tile.isRunning && prefs.indicatorStyle != .none
        TileIndicator(isActive: tile.isActive, hovering: false, systemDock: true)
            .frame(width: icon, height: icon + 2 * SystemDockLook.verticalPadding)
            .scaleEffect(shown ? 1 : 0.2, anchor: .bottom)
            .opacity(shown ? 1 : 0)
            .animation(.spring(duration: 0.35, bounce: Motion.isReduced ? 0 : 0.35), value: shown)
            .allowsHitTesting(false)
    }
}

struct DockLabel: View {
    static let height: CGFloat = 26
    static let maxWidth: CGFloat = 260
    private static let font = NSFont.systemFont(ofSize: 13, weight: .medium)

    @ObservedObject var frames: DockFrames

    static func width(_ text: String) -> CGFloat {
        min(maxWidth, (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up) + 24)
    }

    var body: some View {
        let label = frames.snapshot.label
        if label.opacity > 0 {
            Text(label.text)
                .font(Font(Self.font))
                .lineLimit(1)
                .padding(.horizontal, 11)
                .frame(width: label.width, height: Self.height)
                .background(Capsule().fill(Color(nsColor: .windowBackgroundColor).opacity(0.94)))
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                .opacity(label.opacity)
                .offset(x: label.left, y: -label.bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// Reaches half the gap to each neighbour and the edges of the Dock, so no click falls between two icons.
struct DockHitArea: Shape {
    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: -SystemDockLook.spacing / 2, dy: -SystemDockLook.verticalPadding))
    }
}

struct DockIcon: View {
    let id: String
    let key: String
    let image: NSImage
    let side: CGFloat
    @ObservedObject var feedback: DockFeedback
    @ObservedObject private var themes = ThemeStore.shared
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        // Drawn for the exact size it has on screen: scaling one bitmap for both would leave the resting icon soft.
        let pressed = feedback.pressed == id
        Group {
            if let bitmap = Icons.bitmap(key, image, pixels: pixels(magnified: feedback.isMagnified)) {
                Image(decorative: bitmap, scale: 1).resizable().interpolation(.high)
            } else {
                Image(nsImage: image).resizable().interpolation(.high)
            }
        }
        .frame(width: side, height: side)
        .colorMultiply(Color(white: pressed ? 0.55 : 1))
        .animation(pressed ? nil : .easeOut(duration: 0.2), value: pressed)
        .task(id: "\(side) \(themes.theme.magnify) \(displayScale)") {
            // Ready before the first hover, which would otherwise start with a dropped frame.
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { _ = Icons.bitmap(key, image, pixels: pixels(magnified: true)) }
        }
    }

    private func pixels(magnified: Bool) -> Int {
        let zoom = magnified ? 1 + themes.theme.magnify * SystemDockLook.maxZoom : 1
        return Int((side * zoom * displayScale).rounded(.up))
    }
}

struct TrashItem: View {
    let icon: CGFloat
    let stage: DockStage
    @State private var targeted = false

    var body: some View {
        DockIcon(id: DockItem.trash.id, key: "trash", image: NSImage(named: NSImage.trashEmptyName) ?? NSImage(), side: icon,
                 feedback: stage.feedback)
            .brightness(targeted ? -0.2 : 0)
            .contentShape(DockHitArea())
            .onTapGesture {
                NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash"))
                stage.clicked(.trash)
            }
            .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
                loadFileURLs(providers) { NSWorkspace.shared.recycle($0) }
                return true
            }
            .onChange(of: targeted) { stage.wake() }
            .contextMenu { BarMenu() }
            .accessibilityElement()
            .accessibilityLabel(DockItem.trash.title)
            .accessibilityAddTraits(.isButton)
    }
}

struct BarMenu: View {
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        Toggle(L("Hide the macOS Dock"), isOn: $prefs.hideSystemDock)
        Button(L("Stilldesk Dock Settings…")) { SettingsWindow.show() }
        Button(L("Quit Stilldesk Dock")) { NSApp.terminate(nil) }
    }
}
