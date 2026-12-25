import Foundation

/// Runs the Stilldesk Dock as a child process, so it shares the permissions given to the app that starts it.
public final class DockProcess {
    public static let enabledKey = "dockEnabled"

    private let executable: URL
    private let store: UserDefaults
    private var process: Process?
    public var onChange: (() -> Void)?

    public init(executable: URL, store: UserDefaults = StilldeskInfo.makeStateStore()) {
        self.executable = executable
        self.store = store
    }

    public var isAvailable: Bool { FileManager.default.isExecutableFile(atPath: executable.path) }
    public var isRunning: Bool { process?.isRunning == true }
    /// What the user chose last; the Dock comes back on the next launch when this is on.
    public var isEnabled: Bool { store.bool(forKey: Self.enabledKey) }

    public func startIfEnabled() throws {
        if isEnabled { try launch() }
    }

    public func setEnabled(_ on: Bool) throws {
        if on { try launch() } else { stop() }
        store.set(on, forKey: Self.enabledKey)
    }

    /// Asks the Dock to quit and waits, because it puts the macOS Dock back on its way out.
    public func stop(timeout: TimeInterval = 5) {
        guard let running = process else { return }
        process = nil
        running.terminationHandler = nil
        running.terminate()
        let end = Date().addingTimeInterval(timeout)
        while running.isRunning, Date() < end { usleep(20_000) }
        onChange?()
    }

    private func launch() throws {
        guard !isRunning else { return }
        let next = Process()
        next.executableURL = executable
        next.arguments = ["--hosted"]
        next.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async { self?.ended(ended) }
        }
        try next.run()
        process = next
        onChange?()
    }

    private func ended(_ which: Process) {
        guard which === process else { return }
        process = nil
        // Quit from the Dock's own menu is a choice; a crash is not, so the Dock returns next time.
        if which.terminationReason == .exit, which.terminationStatus == 0 { store.set(false, forKey: Self.enabledKey) }
        onChange?()
    }
}
