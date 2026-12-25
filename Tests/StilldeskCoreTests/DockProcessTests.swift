import StilldeskCore
import Foundation
import Testing

@Suite(.serialized) @MainActor
final class DockProcessTests {
    private let folder: URL
    private let suite: String
    private let store: UserDefaults

    init() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("dock-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        suite = "io.github.chase5ws.baredesk.tests.\(UUID().uuidString)"
        store = try #require(UserDefaults(suiteName: suite))
    }

    deinit {
        store.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private func dock(_ script: String) throws -> DockProcess {
        let file = folder.appendingPathComponent("dock")
        try "#!/bin/bash\n\(script)\n".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        return DockProcess(executable: file, store: store)
    }

    private func wait(_ done: () -> Bool) async {
        let end = Date().addingTimeInterval(5)
        while !done(), Date() < end { try? await Task.sleep(for: .milliseconds(20)) }
    }

    @Test func turnsOnAndOffAndRemembersIt() async throws {
        let mark = folder.appendingPathComponent("restored").path
        let ready = folder.appendingPathComponent("ready").path
        let dock = try dock("trap 'touch \"\(mark)\"; exit 0' TERM\n[ \"$1\" = --hosted ] && touch \"\(ready)\"\nwhile :; do sleep 0.05; done")
        #expect(!dock.isEnabled)
        try dock.setEnabled(true)
        #expect(dock.isRunning)
        #expect(dock.isEnabled)
        await wait { FileManager.default.fileExists(atPath: ready) }
        try dock.setEnabled(false)
        #expect(!dock.isRunning)
        #expect(!dock.isEnabled)
        #expect(FileManager.default.fileExists(atPath: mark), "the Dock was not given time to clean up")
    }

    @Test func stoppingWithTheAppKeepsTheChoice() throws {
        let dock = try dock("exec sleep 30")
        try dock.setEnabled(true)
        dock.stop()
        #expect(!dock.isRunning)
        #expect(dock.isEnabled)
        try dock.startIfEnabled()
        #expect(dock.isRunning)
        dock.stop()
    }

    @Test func quittingFromTheDockTurnsItOffButACrashDoesNot() async throws {
        let quit = try dock("sleep 0.2; exit 0")
        try quit.setEnabled(true)
        await wait { !quit.isRunning && !quit.isEnabled }
        #expect(!quit.isEnabled)

        let crash = try dock("sleep 0.2; kill -9 $$")
        try crash.setEnabled(true)
        await wait { !crash.isRunning }
        try await Task.sleep(for: .milliseconds(100))
        #expect(crash.isEnabled)
    }

    @Test func missingDockIsReported() throws {
        let missing = DockProcess(executable: folder.appendingPathComponent("none"), store: store)
        #expect(!missing.isAvailable)
        #expect(throws: (any Error).self) { try missing.setEnabled(true) }
        #expect(!missing.isEnabled)
    }
}
