import CoreGraphics
import Testing
@testable import ProperBarCore

private let screens: [(id: CGDirectDisplayID, frame: CGRect)] = [
    (1, CGRect(x: 0, y: 0, width: 1920, height: 1080)), (2, CGRect(x: 1920, y: 0, width: 1920, height: 1080)),
]

private func app(_ id: String, at xs: [CGFloat]) -> AppItem {
    AppItem(id: id, pid: 1, name: id, windows: xs.enumerated().map {
        WindowItem(id: CGWindowID($0.offset + 1), pid: 1, title: id, frame: CGRect(x: $0.element, y: 100, width: 800, height: 600))
    })
}

private func shown(_ screen: CGDirectDisplayID, _ apps: [AppItem], pins: [String] = []) -> (apps: [String], pinned: [String]) {
    let result = contentOfScreen(screen, isPrimary: screen == 1, screens: screens, apps: apps, pinned: pins.map { PinnedApp(id: $0, path: "/") })
    return (result.apps.map(\.id), result.pinned.map(\.id))
}

@Test func appsShowOnlyOnTheScreenHoldingTheirWindows() {
    let apps = [app("claude", at: [100]), app("docker", at: [2100])]
    #expect(shown(1, apps).apps == ["claude"])
    #expect(shown(2, apps).apps == ["docker"])
}

@Test func anAppWithWindowsOnBothScreensShowsOnBothWithItsOwnWindows() {
    let apps = [app("finder", at: [100, 2100])]
    #expect(contentOfScreen(1, isPrimary: true, screens: screens, apps: apps, pinned: []).apps[0].windows.map(\.id) == [1])
    #expect(contentOfScreen(2, isPrimary: false, screens: screens, apps: apps, pinned: []).apps[0].windows.map(\.id) == [2])
}

@Test func aStraddlingWindowBelongsToTheScreenHoldingMostOfIt() {
    #expect(shown(1, [app("notes", at: [1700])]).apps == [])
    #expect(shown(2, [app("notes", at: [1700])]).apps == ["notes"])
}

@Test func windowlessAndOffscreenAppsStayOnThePrimaryScreen() {
    let apps = [app("music", at: []), app("lost", at: [9000])]
    #expect(shown(1, apps).apps == ["music", "lost"])
    #expect(shown(2, apps).apps == [])
}

@Test func pinsFollowTheirWindowsAndOtherwiseStayOnThePrimaryScreen() {
    let apps = [app("docker", at: [2100])]
    #expect(shown(1, apps, pins: ["docker", "chrome"]).pinned == ["chrome"])
    #expect(shown(2, apps, pins: ["docker", "chrome"]).pinned == ["docker"])
}

@Test func appsOnADarkScreenCanBeReachedFromThePrimaryOne() {
    let apps = [app("weather", at: [2100])]
    func ids(_ dark: Set<CGDirectDisplayID>) -> [String] {
        contentOfScreen(1, isPrimary: true, screens: screens, apps: apps, pinned: [], keepsPins: true, dark: dark).apps.map(\.id)
    }
    #expect(ids([]) == [])
    #expect(ids([2]) == ["weather"])
}

@Test func theScreenInUseIsTheOneThePointerSettlesOn() {
    var use = ScreenInUse()
    use.update(pointer: 1, screens: [1, 2], dark: [], now: 0)
    #expect(use.id == 1)
    use.update(pointer: 2, screens: [1, 2], dark: [], now: 1)
    #expect(use.id == 1)
    use.update(pointer: 1, screens: [1, 2], dark: [], now: 1.3)
    use.update(pointer: 2, screens: [1, 2], dark: [], now: 1.6)
    #expect(use.id == 1)
    use.update(pointer: 2, screens: [1, 2], dark: [], now: 2.2)
    #expect(use.id == 2)
}

@Test func aDarkOrMissingScreenHandsOverAtOnce() {
    var use = ScreenInUse()
    use.update(pointer: 1, screens: [1, 2], dark: [], now: 0)
    use.update(pointer: 1, screens: [1, 2], dark: [1], now: 1)
    #expect(use.id == 2)
    use.update(pointer: 1, screens: [1], dark: [], now: 2)
    #expect(use.id == 1)
    use.update(pointer: 1, screens: [1, 2], dark: [1, 2], now: 3)
    #expect(use.id == 1)
}
