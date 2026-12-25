import AppKit
import ProperBarCore

/// Applies the "Show notifications on" setting.
enum Notifications {
    private static var mover: NotificationMover?

    /// CrewDeck's helper can move notifications too; two movers with different targets would fight over the window.
    static var movedByCrewDeck: Bool {
        guard UserDefaults.standard.persistentDomain(forName: "com.chase5ws.crewdeck.popup")?["notificationDisplay"] is String else { return false }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: "com.chase5ws.crewdeck.popup").isEmpty
    }

    static func apply(_ display: String) {
        guard !display.isEmpty, !movedByCrewDeck else {
            mover?.stop()
            mover = nil
            return
        }
        if mover == nil {
            mover = NotificationMover(display: display)
            mover?.isDark = { CGDisplayIsAsleep($0.displayID) != 0 }
        }
        mover?.display = display
        mover?.start()
    }
}
