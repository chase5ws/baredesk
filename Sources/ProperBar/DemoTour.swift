import AppKit
import Combine
import ProperBarCore
import SwiftUI

// `--demo-tour full|hover|still|settings|attention` plays the Dock's animations with a drawn cursor; the clicks are sent to our own window only.
extension Demo {
    private static var tour: AnyObject?

    static func runTour(_ name: String) {
        guard let dock else { return }
        Task { @MainActor in
            let tour = Tour(stage: dock.stage, panel: dock.panel)
            self.tour = tour
            try? await Task.sleep(for: .seconds(3))
            switch name {
            case "hover": await tour.hover()
            case "still": await tour.still()
            case "settings": tour.settings()
            case "attention": tour.attention()
            default: await tour.full()
            }
        }
    }
}

@MainActor private final class Tour {
    private let stage: DockStage
    private let panel: NSPanel
    private let cursor = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private var position = CGPoint.zero
    private let started = Date()
    private var window: NSWindow?
    private var subscription: AnyCancellable?

    init(stage: DockStage, panel: NSPanel) {
        self.stage = stage
        self.panel = panel
        let arrow = NSCursor.arrow
        cursor.level = NSWindow.Level(rawValue: NSWindow.Level.aboveBar.rawValue + 1)
        cursor.isOpaque = false
        cursor.backgroundColor = .clear
        cursor.ignoresMouseEvents = true
        cursor.contentView = NSImageView(image: arrow.image)
        cursor.setContentSize(arrow.image.size)
    }

    func hover() async {
        await enter()
        log("hover")
        while true {
            await glide(1.6, to: { self.edge(1) })
            await glide(1.6, to: { self.edge(-1) })
        }
    }

    func still() async {
        await enter()
        await glide(1, to: { self.centre("a:com.apple.Notes") })
        for (name, dx, dy) in [("dock", 0.0, 0.0), ("clear part", 0, 130), ("clear side", 520, 60), ("shadow", 0, -60)] {
            let hit = NSWindow.windowNumber(at: CGPoint(x: position.x + dx, y: position.y + dy), belowWindowWithWindowNumber: cursor.windowNumber)
            log("\(name): \(hit == panel.windowNumber ? "Dock" : "passes through")")
        }
    }

    func settings() {
        guard let screen = panel.screen else { return }
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
        window.styleMask = [.titled]
        window.title = L("Stilldesk Dock Settings")
        window.setFrameOrigin(CGPoint(x: screen.frame.midX - window.frame.width / 2, y: screen.frame.midY - window.frame.height / 2))
        window.orderFrontRegardless()
        self.window = window
        log("window \(window.windowNumber)")
    }

    func attention() {
        LaunchBouncer.shared.start()
        subscription = LaunchBouncer.shared.$bounces.sink { [weak self] in self?.log("bouncing \($0.ids.sorted())") }
    }

    func full() async {
        await enter()
        log("sweep")
        await glide(2, to: { self.edge(1) })
        await glide(1.2, to: { self.centre("a:com.apple.mail") })
        await pause(0.6)
        log("click running")
        await click()
        await pause(1.1)
        await glide(0.7, to: { self.centre("a:com.apple.iCal") })
        await pause(0.3)
        log("click launching")
        await click()
        await pause(3)
        await glide(0.5, to: { CGPoint(x: self.position.x + 40, y: self.position.y + 170) })
        await pause(0.8)
        log("add")
        let apps = Demo.apps
        AppState.shared.demo(apps + [AppItem(id: "com.apple.Maps", pid: 120, bundleURL: URL(fileURLWithPath: "/System/Applications/Maps.app"),
                                             name: "Maps", launchDate: Date(timeIntervalSince1970: 120))])
        await pause(1)
        log("reorder")
        Prefs.shared.manualOrder = ["com.apple.finder", "com.apple.mail", "com.apple.Safari", "com.apple.iCal"]
        await pause(1)
        log("remove")
        AppState.shared.demo(apps)
        await pause(1)
        log("end")
    }

    private func enter() async {
        position = CGPoint(x: edge(-1).x - 40, y: edge(-1).y + 190)
        move()
        cursor.orderFrontRegardless()
        await pause(1)
        await glide(0.6, to: { self.edge(-1) })
    }

    private func edge(_ side: CGFloat) -> CGPoint {
        CGPoint(x: panel.frame.midX + side * 330, y: stage.bottom + stage.dockHeight * 0.45)
    }

    private func centre(_ id: String) -> CGPoint {
        CGPoint(x: stage.rect(id).midX, y: stage.bottom + stage.dockHeight * 0.45)
    }

    private func glide(_ seconds: TimeInterval, to target: () -> CGPoint) async {
        let from = position, start = CACurrentMediaTime()
        var progress = 0.0
        while progress < 1 {
            progress = min(1, (CACurrentMediaTime() - start) / seconds)
            let eased = progress * progress * (3 - 2 * progress), to = target()
            position = CGPoint(x: from.x + (to.x - from.x) * eased, y: from.y + (to.y - from.y) * eased)
            move()
            try? await Task.sleep(for: .milliseconds(12))
        }
    }

    private func move() {
        Demo.pointer = position
        _ = stage.pointerMoved()
        let spot = NSCursor.arrow.hotSpot
        cursor.setFrameOrigin(CGPoint(x: position.x - spot.x, y: position.y - cursor.frame.height + spot.y))
    }

    private func click() async {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            Demo.isPressing = type == .leftMouseDown
            let place = CGPoint(x: position.x - panel.frame.minX, y: position.y - panel.frame.minY)
            if let event = NSEvent.mouseEvent(with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                              windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) {
                panel.sendEvent(event)
            }
            if type == .leftMouseDown { await pause(0.2) }
        }
    }

    private func pause(_ seconds: TimeInterval) async { try? await Task.sleep(for: .seconds(seconds)) }

    private func log(_ step: String) {
        print(String(format: "tour %.2f %@", Date().timeIntervalSince(started), step))
        fflush(stdout)
    }
}
