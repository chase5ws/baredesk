import AppKit
import ProperBarCore

final class LaunchBouncer: ObservableObject {
    static let shared = LaunchBouncer()

    @Published private(set) var bounces = Bounces()
    private var timer: Timer?
    private var announced: Set<String> = []

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        func on(_ name: Notification.Name, _ body: @escaping (String) -> Void) {
            center.addObserver(forName: name, object: nil, queue: .main) { note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                      let id = app.bundleIdentifier else { return }
                body(id)
            }
        }
        on(NSWorkspace.willLaunchApplicationNotification) { [weak self] id in
            self?.announced.insert(id)
            self?.begin(id)
            AppState.shared.tracker.scheduleRefresh()
        }
        on(NSWorkspace.didLaunchApplicationNotification) { [weak self] id in
            // An app that outlasted the time limit must not jump again when it finally reports ready.
            if self?.announced.remove(id) == nil { self?.begin(id) }
            self?.end(id)
        }
        on(NSWorkspace.didTerminateApplicationNotification) { [weak self] id in
            self?.announced.remove(id)
            self?.end(id)
        }
        Attention.observe { [weak self] id, wanted in wanted ? self?.begin(id) : self?.end(id) }
    }

    func begin(_ id: String) {
        guard !Motion.isReduced else { return }
        update { $0.begin(id, at: Date()) }
    }

    func hop(_ id: String) {
        guard !Motion.isReduced else { return }
        update { $0.hop(id, at: Date()) }
    }

    func end(_ id: String) { update { $0.end(id, at: Date()) } }

    private func update(_ change: (inout Bounces) -> Void) {
        var next = bounces
        change(&next)
        next.prune(at: Date())
        if next != bounces { bounces = next }
        timer?.invalidate()
        guard let stop = bounces.nextStop else { return }
        let timer = Timer(timeInterval: max(0.01, stop.timeIntervalSinceNow + 0.01), repeats: false) { [weak self] _ in self?.update { _ in } }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}

// NSApplication.requestUserAttention is only told to the Dock. LaunchServices broadcasts it to anyone, without a permission,
// through this private call; if a future macOS removes it, only this bounce disappears.
enum Attention {
    private typealias Callback = @convention(c) (UInt32, Double, CFDictionary?, CFTypeRef?, UnsafeMutableRawPointer?, Int32, UnsafeRawPointer?) -> Void
    private typealias Schedule = @convention(c) (Int32, Callback, CFTypeRef?, UnsafeMutableRawPointer?, CFRunLoop, CFString) -> UnsafeRawPointer?
    private typealias Modify = @convention(c) (UnsafeRawPointer, UInt32, UnsafePointer<UInt32>?, UInt32, UnsafePointer<UInt32>?, CFArray?, CFArray?) -> Int32
    private typealias CopyItem = @convention(c) (Int32, CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?

    private static let session: Int32 = -2
    private static let wantsAttentionChanged: UInt32 = 0x233
    private static let handle = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_LAZY)
    private static let copyItem = dlsym(handle, "_LSCopyApplicationInformationItem").map { unsafeBitCast($0, to: CopyItem.self) }
    private static var changed: (String, Bool) -> Void = { _, _ in }

    static func observe(_ changed: @escaping (String, Bool) -> Void) {
        guard let schedule = dlsym(handle, "_LSScheduleNotificationFunction").map({ unsafeBitCast($0, to: Schedule.self) }),
              let modify = dlsym(handle, "_LSModifyNotification").map({ unsafeBitCast($0, to: Modify.self) }) else { return }
        self.changed = changed
        let callback: Callback = { _, _, data, app, _, _, _ in
            guard let app, let wanted = (data as? [String: Any])?["LSWantsAttention"] as? Bool,
                  let id = Attention.copyItem?(Attention.session, app, kCFBundleIdentifierKey)?.takeRetainedValue() as? String else { return }
            Attention.changed(id, wanted)
        }
        guard let id = schedule(session, callback, nil, nil, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue) else { return }
        var code = wantsAttentionChanged
        _ = modify(id, 1, &code, 0, nil, nil, nil)
    }
}
