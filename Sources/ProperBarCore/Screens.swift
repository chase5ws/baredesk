import CoreGraphics
import Foundation

public struct ScreenContent: Equatable, Sendable {
    public let apps: [AppItem]
    public let pinned: [PinnedApp]

    public init(apps: [AppItem], pinned: [PinnedApp]) {
        self.apps = apps
        self.pinned = pinned
    }
}

/// With `keepsPins`, a pinned app, and Finder like in the system Dock, also stays on the primary screen while its windows are elsewhere, to be called back from there.
/// Windows on a `dark` screen cannot be seen: their apps join the primary screen, to be called over from there.
/// Each app shows on the screens holding its windows; apps without windows, running or only pinned, stay on the primary screen.
public func contentOfScreen(_ screenID: CGDirectDisplayID, isPrimary: Bool, screens: [(id: CGDirectDisplayID, frame: CGRect)],
                            apps: [AppItem], pinned: [PinnedApp],
                            keepsPins: Bool = false, dark: Set<CGDirectDisplayID> = []) -> ScreenContent {
    func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let common = a.intersection(b)
        return common.isNull ? 0 : common.width * common.height
    }
    func holder(_ window: WindowItem) -> CGDirectDisplayID? {
        screens.max { overlap($0.frame, window.frame) < overlap($1.frame, window.frame) }
            .flatMap { overlap($0.frame, window.frame) > 0 ? $0.id : nil }
    }
    func isHere(_ window: WindowItem) -> Bool { holder(window).map { $0 == screenID } ?? isPrimary }
    let local = apps.compactMap { app -> AppItem? in
        guard !app.windows.isEmpty else { return isPrimary ? app : nil }
        let keepsPin = keepsPins && isPrimary && (app.id == "com.apple.finder" || pinned.contains { $0.id == app.id }
            || app.windows.contains { holder($0).map(dark.contains) ?? false })
        var copy = app
        copy.windows = app.windows.filter(isHere)
        return copy.windows.isEmpty && !keepsPin ? nil : copy
    }
    let here = Set(local.map(\.id)), running = Set(apps.map(\.id))
    return ScreenContent(apps: local, pinned: pinned.filter { here.contains($0.id) || isPrimary && !running.contains($0.id) })
}

/// The screen being used: the one the pointer has settled on, never a dark one while another is lit.
public struct ScreenInUse: Equatable, Sendable {
    public static let settle: TimeInterval = 0.5
    public private(set) var id: CGDirectDisplayID?
    private var candidate: (id: CGDirectDisplayID, since: TimeInterval)?

    public init() {}

    public static func == (a: Self, b: Self) -> Bool { a.id == b.id }

    /// `screens` come primary first.
    public mutating func update(pointer: CGDirectDisplayID?, screens: [CGDirectDisplayID], dark: Set<CGDirectDisplayID>, now: TimeInterval) {
        let lit = screens.filter { !dark.contains($0) }
        let usable = lit.isEmpty ? screens : lit
        if id.map({ !usable.contains($0) }) ?? true { id = usable.first }
        guard let pointer, usable.contains(pointer), pointer != id else { return candidate = nil }
        guard let waiting = candidate, waiting.id == pointer else { return candidate = (pointer, now) }
        if now - waiting.since >= Self.settle {
            id = pointer
            candidate = nil
        }
    }
}
