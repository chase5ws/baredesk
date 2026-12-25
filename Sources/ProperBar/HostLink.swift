import AppKit

/// The Dock runs as a child of Stilldesk (or of another app that embeds it), so macOS counts its permissions as that
/// app's: one grant covers both. It must leave cleanly whenever that app does, or the macOS Dock would stay hidden.
enum HostLink {
    private static var sources: [DispatchSourceProtocol] = []

    static func start() {
        signal(SIGTERM, SIG_IGN)
        let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        term.setEventHandler { NSApp.terminate(nil) }
        term.resume()
        sources.append(term)

        guard ProcessInfo.processInfo.arguments.contains("--hosted") else { return }
        let parent = getppid()
        let exit = DispatchSource.makeProcessSource(identifier: parent, eventMask: .exit, queue: .main)
        exit.setEventHandler { NSApp.terminate(nil) }
        exit.resume()
        sources.append(exit)
        if parent <= 1 || getppid() != parent { DispatchQueue.main.async { NSApp.terminate(nil) } }
    }
}

/// Brings pins and settings over once from ProperBar, which this Dock grew out of.
enum ProperBarImport {
    private static let done = "importedProperBar"

    static func run(into defaults: UserDefaults = .standard, from old: [String: Any]? = UserDefaults.standard.persistentDomain(forName: "fr.manuellandreau.properbar")) {
        guard !defaults.bool(forKey: done) else { return }
        defaults.set(true, forKey: done)
        // "dockBackup" belongs to whichever app hid the macOS Dock and must stay with it.
        for (key, value) in old ?? [:] where key != "dockBackup" && defaults.object(forKey: key) == nil { defaults.set(value, forKey: key) }
    }
}
