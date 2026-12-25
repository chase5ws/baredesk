import AppKit
import ProperBarCore
import SwiftUI

enum BarMode: String, Codable, CaseIterable {
    case taskbar, dock, systemDock
    var label: String {
        switch self {
        case .taskbar: L("Taskbar")
        case .dock: L("Full-width Dock")
        case .systemDock: L("System Dock look")
        }
    }
}

extension BarPosition {
    func stack(spacing: CGFloat) -> AnyLayout {
        isHorizontal ? AnyLayout(HStackLayout(spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))
    }

    var label: String {
        switch self {
        case .bottom: L("Bottom")
        case .top: L("Top")
        case .left: L("Left")
        case .right: L("Right")
        }
    }
}

enum ScreenMode: String, Codable, CaseIterable {
    case perScreen, mirror, single
    var label: String {
        switch self {
        case .perScreen: L("Every display, each with its own apps")
        case .mirror: L("Every display, all the same")
        case .single: L("One display only")
        }
    }
}

enum Theme: String, Codable, CaseIterable {
    case system, light, dark
    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
    var label: String {
        switch self {
        case .system: L("System")
        case .light: L("Light")
        case .dark: L("Dark")
        }
    }
}

enum IndicatorStyle: String, Codable, CaseIterable {
    case pill, line, dot, none
    var label: String {
        switch self {
        case .pill: L("Pill")
        case .line: L("Line (KDE Plasma)")
        case .dot: L("Dot")
        case .none: L("None")
        }
    }
}

struct TileLook: Equatable {
    var indicator: IndicatorStyle
    var thickness: Double
    var length: Double
    var atEdge: Bool
    var radius: Double
    var hoverZoom: Bool
    var hoverHighlight: Bool
}

enum TileStyle: String, CaseIterable {
    case macOS, plasma, dots, custom

    var label: String {
        switch self {
        case .macOS: "macOS"
        case .plasma: "KDE Plasma"
        case .dots: L("Dots (Dock)")
        case .custom: L("Custom")
        }
    }

    var look: TileLook? {
        switch self {
        case .macOS: TileLook(indicator: .pill, thickness: 3, length: 0.4, atEdge: true, radius: 7, hoverZoom: true, hoverHighlight: true)
        case .plasma: TileLook(indicator: .line, thickness: 3, length: 1, atEdge: true, radius: 3, hoverZoom: false, hoverHighlight: true)
        case .dots: TileLook(indicator: .dot, thickness: 4, length: 0.4, atEdge: true, radius: 7, hoverZoom: true, hoverHighlight: false)
        case .custom: nil
        }
    }
}

extension Grouping {
    var label: String {
        switch self {
        case .automatic: L("Automatic")
        case .always: L("Always")
        case .never: L("Never")
        }
    }
}

enum GroupClick: String, Codable, CaseIterable {
    case windows, macOS, plasma
    var label: String {
        switch self {
        case .windows: L("Windows: show previews, click again to minimize")
        case .macOS: L("macOS: bring the whole app forward")
        case .plasma: L("KDE Plasma: cycle through windows")
        }
    }
}

extension AppOrder {
    var label: String {
        switch self {
        case .manual: L("Manual (drag and drop)")
        case .launch: L("Launch order")
        case .alphabetical: L("By name")
        }
    }
}

final class Prefs: ObservableObject {
    static let shared = Prefs()

    @Published var mode = load("mode", BarMode.systemDock) { didSet { store("mode", mode) } }
    @Published var position = load("position", BarPosition.bottom) { didSet { store("position", position) } }
    @Published var barHeight = load("barHeight", legacyBarHeight()) { didSet { store("barHeight", barHeight) } }
    @Published var grouping = load("grouping", Grouping.automatic) { didSet { store("grouping", grouping) } }
    @Published var order = load("order", AppOrder.manual) { didSet { store("order", order) } }
    @Published var groupClick = load("groupClick", GroupClick.macOS) { didSet { store("groupClick", groupClick) } }
    @Published var iconSize = load("iconSize", 44.0) { didSet { store("iconSize", iconSize) } }
    @Published var tilePadding = load("tilePadding", 8.0) { didSet { store("tilePadding", tilePadding) } }
    @Published var tileSpacing = load("tileSpacing", 2.0) { didSet { store("tileSpacing", tileSpacing) } }
    @Published var launcherSymbol = load("launcherSymbol", "apple.logo") { didSet { store("launcherSymbol", launcherSymbol) } }
    @Published var launcherImagePath = load("launcherImagePath", "") { didSet { store("launcherImagePath", launcherImagePath) } }
    @Published var launcherFollowsIconSize = load("launcherFollowsIconSize", true) {
        didSet { store("launcherFollowsIconSize", launcherFollowsIconSize) }
    }
    @Published var maxTileWidth = load("maxTileWidth", 232.0) { didSet { store("maxTileWidth", maxTileWidth) } }
    @Published var indicatorStyle = load("indicatorStyle", IndicatorStyle.dot) { didSet { store("indicatorStyle", indicatorStyle) } }
    @Published var indicatorThickness = load("indicatorThickness", 4.0) { didSet { store("indicatorThickness", indicatorThickness) } }
    @Published var indicatorLength = load("indicatorLength", 0.4) { didSet { store("indicatorLength", indicatorLength) } }
    @Published var indicatorAtEdge = load("indicatorAtEdge", true) { didSet { store("indicatorAtEdge", indicatorAtEdge) } }
    @Published var tileRadius = load("tileRadius", 7.0) { didSet { store("tileRadius", tileRadius) } }
    @Published var hoverZoom = load("hoverZoom", true) { didSet { store("hoverZoom", hoverZoom) } }
    @Published var hoverHighlight = load("hoverHighlight", false) { didSet { store("hoverHighlight", hoverHighlight) } }
    @Published var autoHide = load("autoHide", false) { didSet { store("autoHide", autoHide) } }
    @Published var keepWindowsClear = load("keepWindowsClear", true) { didSet { store("keepWindowsClear", keepWindowsClear) } }
    @Published var followsUse = load("followsUse", true) { didSet { store("followsUse", followsUse) } }
    @Published var followsClick = load("followsClick", true) { didSet { store("followsClick", followsClick) } }
    @Published var screenMode = load("screenMode", ScreenMode.perScreen) { didSet { store("screenMode", screenMode) } }
    /// Where macOS notifications go: empty leaves them alone, else "auto", "active" or a display name.
    @Published var notificationDisplay = load("notificationDisplay", "") { didSet { store("notificationDisplay", notificationDisplay) } }
    @Published var singleScreenName = load("singleScreenName", "") { didSet { store("singleScreenName", singleScreenName) } }
    @Published var theme = load("theme", Theme.system) {
        didSet {
            store("theme", theme)
            NSApp.appearance = theme.appearance
        }
    }
    @Published var showPreviews = load("showPreviews", false) { didSet { store("showPreviews", showPreviews) } }
    @Published var showBadges = load("showBadges", true) { didSet { store("showBadges", showBadges) } }
    @Published var showFavorites = load("showFavorites", true) { didSet { store("showFavorites", showFavorites) } }
    @Published var showTray = load("showTray", false) { didSet { store("showTray", showTray) } }
    @Published var showClock = load("showClock", false) { didSet { store("showClock", showClock) } }
    @Published var showDesktopEdge = load("showDesktopEdge", false) { didSet { store("showDesktopEdge", showDesktopEdge) } }
    @Published var hideSystemDock = load("hideSystemDock", false) {
        didSet {
            store("hideSystemDock", hideSystemDock)
            DockHider.apply(hideSystemDock)
        }
    }
    @Published var pinned = load("pinned", [PinnedApp]()) { didSet { store("pinned", pinned) } }
    @Published var manualOrder = load("manualOrder", [String]()) { didSet { store("manualOrder", manualOrder) } }
    @Published var favorites = load("favorites", [String]()) { didSet { store("favorites", favorites) } }
    @Published var startFolders = load("startFolders", [String]()) { didSet { store("startFolders", startFolders) } }

    var tileStyle: TileStyle {
        get { TileStyle.allCases.first { $0.look == tileLook } ?? .custom }
        set {
            guard let look = newValue.look else { return }
            indicatorStyle = look.indicator
            indicatorThickness = look.thickness
            indicatorLength = look.length
            indicatorAtEdge = look.atEdge
            tileRadius = look.radius
            hoverZoom = look.hoverZoom
            hoverHighlight = look.hoverHighlight
        }
    }

    private var tileLook: TileLook {
        TileLook(indicator: indicatorStyle, thickness: indicatorThickness, length: indicatorLength, atEdge: indicatorAtEdge,
                 radius: tileRadius, hoverZoom: hoverZoom, hoverHighlight: hoverHighlight)
    }

    static let crossInset: CGFloat = 4
    static let minTaskbarTileWidth: CGFloat = 132

    var thickness: CGFloat { CGFloat(barHeight) }
    var isCompact: Bool { barHeight < 38 }
    var tileCross: CGFloat { thickness - 2 * Self.crossInset }
    var iconSide: CGFloat { min(CGFloat(iconSize), tileCross) }
    func squareSide(icon: CGFloat) -> CGFloat { min(tileCross, icon + CGFloat(tilePadding)) }
    var launcherIconSide: CGFloat { launcherFollowsIconSize ? iconSide : (tileCross * 0.65).rounded() }

    static let launcherSymbols: [(name: String, symbol: String)] = [
        (L("Apple"), "apple.logo"),
        (L("Grid"), "square.grid.2x2.fill"),
        (L("Dot"), "circle.grid.3x3.fill"),
        ("Command", "command"),
        (L("Sparkles"), "sparkles"),
        (L("House"), "house.fill"),
        (L("Stack"), "square.stack.3d.up.fill"),
        (L("Paper plane"), "paperplane.fill"),
    ]

    var barThickness: CGFloat {
        if position.isHorizontal { return thickness }
        return mode == .taskbar ? 150 + thickness * 1.5 : thickness + 8
    }

    func togglePin(id: String, url: URL) {
        if let i = pinned.firstIndex(where: { $0.id == id }) {
            pinned.remove(at: i)
            return
        }
        pinned.append(PinnedApp(id: id, path: url.path))
        if !manualOrder.contains(id) { manualOrder.append(id) }
    }

    func importDockPins() {
        if defaults.data(forKey: "pinned") == nil {
            dockItems("persistent-apps").forEach(pin)
            if pinned.isEmpty { pinned = [] }
        }
        if defaults.data(forKey: "favorites") == nil { favorites = dockItems("persistent-others").map(\.path) }
    }

    private func dockItems(_ key: String) -> [URL] {
        let tiles = CFPreferencesCopyAppValue(key as CFString, "com.apple.dock" as CFString) as? [[String: Any]] ?? []
        return tiles.compactMap { tile in
            guard let file = (tile["tile-data"] as? [String: Any])?["file-data"] as? [String: Any],
                  let string = file["_CFURLString"] as? String, let url = URL(string: string), url.isFileURL,
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            return url
        }
    }

    func pin(appAt url: URL) {
        guard let id = Bundle(url: url)?.bundleIdentifier, !pinned.contains(where: { $0.id == id }) else { return }
        togglePin(id: id, url: url)
    }
}

private func load<T: Codable>(_ key: String, _ fallback: T) -> T {
    guard let data = defaults.data(forKey: key),
          let value = try? JSONDecoder().decode(T.self, from: data) else { return fallback }
    return value
}

// The height used to be one of four presets saved under "size".
private func legacyBarHeight() -> Double {
    switch load("size", "") {
    case "small": 34
    case "large": 52
    case "xlarge": 64
    case "medium": 42
    default: 64
    }
}

private func store<T: Codable>(_ key: String, _ value: T) {
    defaults.set(try? JSONEncoder().encode(value), forKey: key)
}

private let defaults = Demo.isOn ? UserDefaults(suiteName: Demo.suite)! : UserDefaults.standard
