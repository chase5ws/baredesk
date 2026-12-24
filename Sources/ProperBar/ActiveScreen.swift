import AppKit
import ProperBarCore

/// Which screen the user is on: its Dock is the full one. `darkScreens` (names) is written from outside, by whatever knows a monitor is off.
final class ActiveScreen: ObservableObject {
    static let shared = ActiveScreen()

    @Published private(set) var id: CGDirectDisplayID = NSScreen.screens.first?.displayID ?? 0
    @Published private(set) var dark: Set<CGDirectDisplayID> = []
    private var use = ScreenInUse()

    private init() {
        guard !Demo.isOn else { return }
        Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }.tolerance = 0.05
        tick()
    }

    func isPrimary(_ screen: NSScreen) -> Bool {
        Prefs.shared.screenMode == .perScreen && Prefs.shared.followsUse && !Demo.isOn ? screen.displayID == id : screen == NSScreen.screens.first
    }

    private func tick() {
        // An icon or a window being dragged must not see the Dock change under it.
        guard NSEvent.pressedMouseButtons == 0 else { return }
        let screens = NSScreen.screens, mouse = NSEvent.mouseLocation
        let names = Set(UserDefaults.standard.stringArray(forKey: "darkScreens") ?? [])
        let off = Set(screens.filter { names.contains($0.localizedName) || CGDisplayIsAsleep($0.displayID) != 0 }.map(\.displayID))
        if off != dark { dark = off }
        use.update(pointer: screens.first { NSMouseInRect(mouse, $0.frame, false) }?.displayID, screens: screens.map(\.displayID),
                   dark: off, now: ProcessInfo.processInfo.systemUptime)
        if let next = use.id, next != id { id = next }
    }
}
