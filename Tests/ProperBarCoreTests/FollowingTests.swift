import CoreGraphics
import Testing
@testable import ProperBarCore

private let main = FollowScreen(id: 1, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), visible: CGRect(x: 0, y: 0, width: 1920, height: 1049), area: CGRect(x: 0, y: 96, width: 1920, height: 953))
private let right = FollowScreen(id: 2, frame: CGRect(x: 1920, y: 0, width: 1920, height: 1080), visible: CGRect(x: 1920, y: 0, width: 1920, height: 1080), area: CGRect(x: 1920, y: 96, width: 1920, height: 984))
private let laptop = FollowScreen(id: 3, frame: CGRect(x: -1280, y: -300, width: 1280, height: 800), visible: CGRect(x: -1280, y: -300, width: 1280, height: 775), area: CGRect(x: -1280, y: -204, width: 1280, height: 679))
private let screens = [main, right, laptop]

private func window(_ id: CGWindowID, x: CGFloat, y: CGFloat = 200, minimized: Bool = false, focused: Bool = false) -> WindowItem {
    WindowItem(id: id, pid: 1, title: "", isMinimized: minimized, isFocused: focused, frame: CGRect(x: x, y: y, width: 800, height: 600))
}

@Test func aWindowAlreadyOnTheClickedScreenIsLeftThere() {
    let windows = [window(1, x: 2100, focused: true), window(2, x: 100)]
    #expect(followPlan(windows: windows, to: 1, screens: screens) == .stay(windows[1]))
    let minimized = [window(1, x: 2100), window(2, x: 100, minimized: true)]
    #expect(followPlan(windows: minimized, to: 1, screens: screens) == .stay(minimized[1]))
}

@Test func theMostRecentWindowComesOver() {
    let windows = [window(1, x: 2100, minimized: true), window(2, x: 2200), window(3, x: 2300, focused: true)]
    #expect(followPlan(windows: windows, to: 1, screens: screens) == .bring(windows[2]))
    #expect(followPlan(windows: Array(windows.prefix(2)), to: 1, screens: screens) == .bring(windows[1]))
    #expect(followPlan(windows: Array(windows.prefix(1)), to: 1, screens: screens) == .bring(windows[0]))
}

@Test func aWindowOutsideEveryScreenIsBroughtBack() {
    let lost = window(1, x: 9000)
    #expect(screenHolding(lost.frame, screens) == nil)
    #expect(followPlan(windows: [lost], to: 2, screens: screens) == .bring(lost))
    #expect(main.area.contains(followedFrame(lost.frame, from: main.area, to: main.area, canResize: true)))
}

@Test func anAppWithoutWindowsWaitsForItsFirst() {
    #expect(followPlan(windows: [], to: 1, screens: screens) == .wait)
}

@Test func theWindowKeepsItsRelativePlace() {
    let size = CGSize(width: 700, height: 500)
    for (from, to) in [(right, main), (main, laptop), (laptop, right)] {
        let centred = CGRect(x: from.area.midX - 350, y: from.area.midY - 250, width: 700, height: 500)
        let moved = followedFrame(centred, from: from.area, to: to.area, canResize: true)
        #expect(abs(moved.midX - to.area.midX) <= 1 && abs(moved.midY - to.area.midY) <= 1)
        let corner = CGRect(origin: CGPoint(x: from.area.maxX - 700, y: from.area.maxY - 500), size: size)
        let cornered = followedFrame(corner, from: from.area, to: to.area, canResize: true)
        #expect(cornered.maxX == to.area.maxX && cornered.maxY == to.area.maxY && cornered.size == size)
    }
}

@Test func theWindowAlwaysLandsInsideTheClearArea() {
    for x in stride(from: CGFloat(1500), through: 3800, by: 230) {
        for y in stride(from: CGFloat(-300), through: 1000, by: 130) {
            let moved = followedFrame(CGRect(x: x, y: y, width: 900, height: 640), from: right.area, to: laptop.area, canResize: true)
            #expect(laptop.area.contains(moved) && moved.size == CGSize(width: 900, height: 640))
        }
    }
}

@Test func onlyAnOversizeResizableWindowShrinks() {
    let large = CGRect(x: 1920, y: 96, width: 1920, height: 984)
    #expect(followedFrame(large, from: right.area, to: laptop.area, canResize: true) == laptop.area)
    let fixed = followedFrame(large, from: right.area, to: laptop.area, canResize: false)
    #expect(fixed.size == large.size)
    #expect(fixed.minX == laptop.area.minX && fixed.maxY == laptop.area.maxY)
}

@Test func theClearAreaLeavesOutTheBarOnAnyEdge() {
    let visible = CGRect(x: -100, y: 0, width: 1000, height: 800)
    func area(_ bar: CGRect, _ edge: BarPosition) -> CGRect { clearArea(visible: visible, bar: bar, edge: edge) }
    #expect(area(CGRect(x: -100, y: 5, width: 1000, height: 91), .bottom) == CGRect(x: -100, y: 96, width: 1000, height: 704))
    #expect(area(CGRect(x: -100, y: 760, width: 1000, height: 40), .top) == CGRect(x: -100, y: 0, width: 1000, height: 760))
    #expect(area(CGRect(x: -100, y: 0, width: 60, height: 800), .left) == CGRect(x: -40, y: 0, width: 940, height: 800))
    #expect(area(CGRect(x: 840, y: 0, width: 60, height: 800), .right) == CGRect(x: -100, y: 0, width: 940, height: 800))
}

@Test func halvesAndQuartersAreTiledButFreeAndFullWindowsAreNot() {
    let area = right.area
    let half = CGRect(x: area.minX, y: area.minY, width: 960, height: area.height)
    #expect(isTiled(half, in: [right]) && isTiled(half.insetBy(dx: 5, dy: 5), in: [right]))
    #expect(isTiled(CGRect(x: area.midX, y: area.midY, width: 960, height: 492), in: [right]))
    #expect(isTiled(CGRect(x: area.minX, y: area.minY, width: 1920, height: 492), in: [right]))
    #expect(isTiled(CGRect(x: 0, y: 0, width: 960, height: 1049), in: [main]) && isTiled(CGRect(x: 0, y: 96, width: 960, height: 953), in: [main]))
    #expect(!isTiled(area, in: [right]))
    #expect(!isTiled(CGRect(x: 2400, y: 300, width: 960, height: 492), in: [right]))
}

@Test func aSlideStartsAndLandsExactlyAndNeverTurnsBack() {
    let start = CGPoint(x: 2100, y: 300), end = CGPoint(x: -900, y: 120)
    #expect(slidOrigin(from: start, to: end, progress: 0) == start)
    #expect(slidOrigin(from: start, to: end, progress: 1.4) == end)
    let xs = stride(from: 0.0, through: 1, by: 0.05).map { slidOrigin(from: start, to: end, progress: $0).x }
    #expect(zip(xs, xs.dropFirst()).allSatisfy { $0 >= $1 })
    #expect(xs[0] - xs[1] > xs[19] - xs[20])
}

@Test func followingKeepsPinsOnThePrimaryScreenToo() {
    let app = AppItem(id: "settings", pid: 7, name: "Settings", windows: [window(1, x: 2100)])
    let pins = [PinnedApp(id: "settings", path: "/")], places = [(id: main.id, frame: main.frame), (id: right.id, frame: right.frame)]
    let primary = contentOfScreen(1, isPrimary: true, screens: places, apps: [app], pinned: pins, keepsPins: true)
    #expect(primary.apps.map(\.pid) == [7] && primary.apps[0].windows.isEmpty && primary.pinned == pins)
    #expect(contentOfScreen(2, isPrimary: false, screens: places, apps: [app], pinned: pins, keepsPins: true).apps[0].windows.count == 1)
    #expect(contentOfScreen(1, isPrimary: true, screens: places, apps: [app], pinned: [], keepsPins: true).apps.isEmpty)
}

@Test func followingKeepsFinderOnThePrimaryScreenWithoutAPin() {
    let app = AppItem(id: "com.apple.finder", pid: 7, name: "Finder", windows: [window(1, x: 2100)])
    let places = [(id: main.id, frame: main.frame), (id: right.id, frame: right.frame)]
    let primary = contentOfScreen(1, isPrimary: true, screens: places, apps: [app], pinned: [], keepsPins: true)
    #expect(primary.apps.map(\.pid) == [7] && primary.apps[0].windows.isEmpty)
    #expect(contentOfScreen(2, isPrimary: false, screens: places, apps: [app], pinned: [], keepsPins: true).apps[0].windows.count == 1)
}
