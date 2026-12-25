import CoreGraphics
import Testing
@testable import ProperBarCore

private typealias M = NotificationMover
private let hd = CGSize(width: 1920, height: 1080)
private let two = [CGRect(x: 0, y: 0, width: 1920, height: 1080), CGRect(x: 1920, y: 0, width: 1920, height: 1080)]
private let onSecond = CGPoint(x: 2500, y: 500)

@Test func notificationsLandAtTheTargetsTopRight() {
    #expect(M.origin(window: hd, target: CGRect(x: 1920, y: 0, width: 1920, height: 1080)) == CGPoint(x: 1920, y: 0), "right display")
    #expect(M.origin(window: hd, target: CGRect(x: -2560, y: -200, width: 2560, height: 1440)) == CGPoint(x: -1920, y: -200), "left display")
    #expect(M.origin(window: hd, target: CGRect(x: 1920, y: 0, width: 1280, height: 720)) == CGPoint(x: 1280, y: 0), "narrow display aligns right edge")
}

@Test func aDisplayIsPickedByName() {
    #expect(M.pick("auto", names: ["A", "B", "C"]) == 1, "auto picks second display")
    #expect(M.pick("C", names: ["A", "B", "C"]) == 2, "named display")
    #expect(M.pick("A", names: ["A", "B"]) == nil, "main display is left alone")
    #expect(M.pick("X", names: ["A", "B"]) == nil, "missing display is left alone")
    #expect(M.pick("auto", names: ["A"]) == nil, "single display is left alone")
    #expect(M.pick(nil, names: ["A", "B"]) == nil, "off")
    #expect(M.pick("active", names: ["A", "B"]) == nil, "active is not a fixed display")
}

@Test func theDisplayInUseIsThePointersUnlessDark() {
    #expect(M.inUse(pointer: onSecond, screens: two, dark: []) == 1, "in use: pointer's display")
    #expect(M.inUse(pointer: onSecond, screens: two, dark: [1]) == 0, "in use: not a dark display")
    #expect(M.inUse(pointer: onSecond, screens: two, dark: [0, 1]) == 0, "in use: all dark")
}

@Test func onlyNewNotificationsFollow() {
    #expect(M.follow(ids: ["a"], seen: nil, now: 1, inUse: 0, dark: []) == 0, "follow: first look")
    #expect(M.follow(ids: ["a", "b"], seen: ["a"], now: 1, inUse: 0, dark: []) == 0, "follow: new notification")
    #expect(M.follow(ids: ["b"], seen: ["a"], now: 1, inUse: 0, dark: []) == 0, "follow: replaced notification")
    #expect(M.follow(ids: ["a"], seen: ["a"], now: 1, inUse: 0, dark: []) == 1, "follow: showing ones stay")
    #expect(M.follow(ids: ["a"], seen: ["a", "b"], now: 1, inUse: 0, dark: []) == 1, "follow: dismissing one stays")
    #expect(M.follow(ids: [], seen: [], now: 1, inUse: 0, dark: []) == 0, "follow: empty goes along")
    #expect(M.follow(ids: ["a"], seen: ["a"], now: 1, inUse: 0, dark: [1]) == 0, "follow: leaves a dark display")
    #expect(M.follow(ids: ["a"], seen: ["a"], now: nil, inUse: 0, dark: []) == 0, "follow: off every display")
}
