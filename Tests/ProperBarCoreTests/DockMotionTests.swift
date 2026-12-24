import Testing
@testable import ProperBarCore

private let metrics = DockMetrics(spacing: 4, sidePadding: 9, separatorWidth: 25)

private func dock(_ ids: [String], zoom: Double = 0.5) -> DockMotion {
    var dock = DockMotion(metrics: metrics)
    dock.zoom = zoom
    dock.setSlots(ids.map { DockSlot(id: $0) }, icon: 60, animated: false)
    return dock
}

private func settle(_ dock: inout DockMotion) {
    for _ in 0..<240 where !dock.isSettled { dock.step(1.0 / 60) }
}

private let ids = (0..<12).map { "app\($0)" }

@Test func aRestingDockIsEvenlySpacedAroundItsCentre() {
    let dock = dock(ids)
    #expect(dock.restWidth == metrics.length(items: 12, separators: 0, icon: 60))
    #expect(dock.isSettled)
    let places = ids.compactMap { dock.placements[$0] }
    #expect(places.allSatisfy { $0.scale == 1 })
    #expect(zip(places, places.dropFirst()).allSatisfy { abs($1.midX - $0.midX - 64) < 0.001 })
    #expect(abs(places[0].midX + places[11].midX) < 0.001)
}

@Test func theIconUnderTheCursorGrowsMostAndNeighboursFallOff() throws {
    var dock = dock(ids)
    let x = try #require(dock.placements["app5"]).midX
    dock.setCursor(x)
    settle(&dock)
    let scales = ids.compactMap { dock.placements[$0]?.scale }
    #expect(scales[5] > 1.45 && scales[5] <= 1.5)
    #expect(abs(scales[4] - scales[6]) < 0.001)
    #expect(scales[5] > scales[6] && scales[6] > scales[7] && scales[7] > 1)
    #expect(scales[0] == 1 && scales[11] == 1)
    #expect(abs(try #require(dock.placements["app5"]).midX - x) < 0.001)
}

@Test func neighboursArePushedAsideWithoutOverlapping() throws {
    var dock = dock(ids)
    for x in stride(from: -400.0, through: 400, by: 7) {
        dock.setCursor(x)
        settle(&dock)
        let places = ids.compactMap { dock.placements[$0] }
        #expect(zip(places, places.dropFirst()).allSatisfy { abs($0.maxX - $1.minX) < 0.001 && $1.midX - $0.midX >= 60 })
        let bounds = dock.bounds
        #expect(bounds.minX < places[0].minX && bounds.maxX > places[11].maxX)
        let overhang = DockMotion.overhang(icon: 60, zoom: 0.5, metrics: metrics)
        #expect(bounds.minX >= -dock.restWidth / 2 - overhang - 0.001 && bounds.maxX <= dock.restWidth / 2 + overhang + 0.001)
    }
}

@Test func slidingTheCursorNeverMakesAnIconJump() throws {
    var dock = dock(ids)
    dock.setCursor(-300)
    settle(&dock)
    var last = dock.placements
    for x in stride(from: -300.0, through: 300, by: 1) {
        dock.setCursor(x)
        dock.step(1.0 / 60)
        for id in ids {
            let old = try #require(last[id]), new = try #require(dock.placements[id])
            #expect(abs(new.midX - old.midX) < 1 && abs(new.scale - old.scale) < 0.02)
        }
        last = dock.placements
    }
}

@Test func theCursorStaysOverTheIconItPointsAt() throws {
    var dock = dock(ids)
    let x = try #require(dock.placements["app3"]).midX + 20
    #expect(dock.id(at: x) == "app3")
    dock.setCursor(x)
    settle(&dock)
    #expect(dock.id(at: x) == "app3")
    #expect(dock.id(at: 5000) == nil)
}

@Test func leavingShrinksBackToTheExactRestingLayout() {
    var dock = dock(ids)
    let rest = dock.placements
    dock.setCursor(40)
    settle(&dock)
    #expect(dock.isMagnified)
    dock.setCursor(nil)
    settle(&dock)
    #expect(dock.isSettled && !dock.isMagnified)
    #expect(dock.placements == rest)
}

@Test func withoutZoomTheCursorChangesNothing() {
    var dock = dock(ids, zoom: 0)
    let rest = dock.placements
    dock.setCursor(40)
    settle(&dock)
    #expect(dock.placements == rest)
    #expect(!dock.isMagnified)
}

@Test func aNewIconGrowsFromNothingWhileOthersMakeRoom() throws {
    var dock = dock(["a", "b"])
    let width = dock.restWidth
    dock.setSlots(["a", "new", "b"].map { DockSlot(id: $0) }, icon: 60, animated: true)
    #expect(dock.placements["new"]?.scale == 0)
    #expect(abs(dock.restWidth - width) < 0.001)
    dock.step(0.08)
    let scale = try #require(dock.placements["new"]).scale
    #expect(scale > 0 && scale < 1)
    settle(&dock)
    #expect(dock.placements["new"]?.scale == 1)
    #expect(abs(dock.restWidth - width - 64) < 0.001)
}

@Test func aLeavingIconShrinksInPlaceThenGoes() {
    var dock = dock(["a", "b", "c"])
    dock.setSlots(["a", "c"].map { DockSlot(id: $0) }, icon: 60, animated: true)
    #expect(dock.ids == ["a", "b", "c"])
    dock.step(0.05)
    #expect(dock.id(at: 0) != "b")
    settle(&dock)
    #expect(dock.ids == ["a", "c"])
}

@Test func reorderedIconsSlideFromWhereTheyWere() throws {
    var dock = dock(["a", "b", "c"])
    let before = dock.placements
    dock.setSlots(["c", "a", "b"].map { DockSlot(id: $0) }, icon: 60, animated: true)
    for id in ["a", "b", "c"] {
        #expect(abs(try #require(dock.placements[id]).midX - (try #require(before[id]).midX)) < 0.001)
    }
    settle(&dock)
    #expect(try #require(dock.placements["c"]).midX < (try #require(dock.placements["a"]).midX))
    #expect(dock.isSettled)
}

@Test func withoutAnimationChangesApplyAtOnce() {
    var dock = dock(["a", "b", "c"])
    dock.setSlots(["c", "d"].map { DockSlot(id: $0) }, icon: 48, animated: false)
    #expect(dock.ids == ["c", "d"])
    #expect(dock.isSettled)
    #expect(dock.iconSide == 48)
}

@Test func iconsShrinkOnlyWhenTheMagnifiedDockWouldLeaveTheScreen() {
    #expect(metrics.fittedIcon(preferred: 73, items: 10, separators: 1, available: 1900, zoom: 0.5) == 73)
    let icon = metrics.fittedIcon(preferred: 73, items: 30, separators: 1, available: 1900, zoom: 0.5)
    #expect(icon < 73 && icon == icon.rounded())
    let width = metrics.length(items: 30, separators: 1, icon: icon)
    #expect(width + 2 * DockMotion.overhang(icon: icon, zoom: 0.5, metrics: metrics) <= 1900)
    #expect(metrics.fittedIcon(preferred: 73, items: 500, separators: 0, available: 1900, zoom: 1) == 16)
}

@Test func aSpringSurvivesALateFrame() {
    var spring = Spring(0, target: 1)
    spring.step(5, speed: 24, tolerance: 0.001)
    #expect(spring.isSettled && spring.value == 1)
}
