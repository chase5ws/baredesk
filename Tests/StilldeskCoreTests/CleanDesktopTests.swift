import StilldeskCore
import Foundation
import Testing

@Suite("CleanDesktop")
final class CleanDesktopTests {
    private var suitesToClean: [String] = []
    private var tempDirsToClean: [URL] = []
    private var cfDomainsToClean: [String] = []

    deinit {
        for suite in suitesToClean {
            cleanupIsolatedDefaults(suiteName: suite)
        }
        for domain in cfDomainsToClean {
            cleanupCFPreferencesDomain(domain, keys: CleanDesktop.keys)
        }
        for dir in tempDirsToClean {
            try? FileManager.default.removeItem(at: dir)
        }
    }

    private func makeStore() -> UserDefaults {
        let (suite, defaults) = makeIsolatedDefaults()
        suitesToClean.append(suite)
        return defaults
    }

    private func makeTempImage(named name: String = "wallpaper.png") throws -> String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("stilldesk-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirsToClean.append(dir)
        let file = dir.appendingPathComponent(name)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: file)
        return file.path
    }

    @Test func enableBacksUpAndDisableRestoresPreviousValues() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.wm.\(UUID().uuidString)"
        let store = makeStore()

        prefs.setBool(true, forKey: "StandardHideDesktopIcons", domain: domain)
        prefs.setBool(false, forKey: "StandardHideWidgets", domain: domain)

        let clean = CleanDesktop(
            domain: domain,
            store: store,
            preferences: prefs,
            readWallpapers: { [:] },
            setWallpaper: { _, _ in }
        )

        #expect(!clean.isOn)

        if case .failure(let error) = clean.setEnabled(true) {
            Issue.record("Unexpected failure: \(error.message)")
        }

        #expect(clean.isOn)
        for key in CleanDesktop.keys {
            #expect(prefs.boolValue(forKey: key, domain: domain) == true)
        }

        let backup = store.dictionary(forKey: CleanDesktop.previousKey) as? [String: String]
        #expect(backup?["StandardHideDesktopIcons"] == "true")
        #expect(backup?["StandardHideWidgets"] == "false")
        #expect(backup?["StageManagerHideWidgets"] == "unset")

        if case .failure(let error) = clean.setEnabled(false) {
            Issue.record("Unexpected failure: \(error.message)")
        }

        #expect(!clean.isOn)
        #expect(prefs.boolValue(forKey: "StandardHideDesktopIcons", domain: domain) == true)
        #expect(prefs.boolValue(forKey: "StandardHideWidgets", domain: domain) == false)
        #expect(prefs.boolValue(forKey: "StageManagerHideWidgets", domain: domain) == nil)
        #expect(store.dictionary(forKey: CleanDesktop.previousKey) == nil)
    }

    @Test func repeatedEnableDoesNotOverwriteBackup() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.wm.\(UUID().uuidString)"
        let store = makeStore()

        prefs.setBool(false, forKey: "StandardHideDesktopIcons", domain: domain)

        let clean = CleanDesktop(
            domain: domain,
            store: store,
            preferences: prefs,
            readWallpapers: { [:] },
            setWallpaper: { _, _ in }
        )

        clean.setEnabled(true)
        clean.setEnabled(true)

        let backup = store.dictionary(forKey: CleanDesktop.previousKey) as? [String: String]
        #expect(backup?["StandardHideDesktopIcons"] == "false")
        #expect(backup?["StandardHideWidgets"] == "unset")
        #expect(backup?["StageManagerHideWidgets"] == "unset")

        clean.setEnabled(false)
        #expect(prefs.boolValue(forKey: "StandardHideDesktopIcons", domain: domain) == false)
        #expect(prefs.boolValue(forKey: "StandardHideWidgets", domain: domain) == nil)
        #expect(prefs.boolValue(forKey: "StageManagerHideWidgets", domain: domain) == nil)
    }

    @Test func rememberCurrentWallpapers() {
        let prefs = InMemoryPreferencesStore()
        let store = makeStore()

        let clean = CleanDesktop(
            domain: "test.wm.\(UUID().uuidString)",
            store: store,
            preferences: prefs,
            readWallpapers: { ["disp-1": "/tmp/a.png", "disp-2": "/tmp/b.png"] },
            setWallpaper: { _, _ in }
        )

        if case .failure(let error) = clean.rememberCurrent() {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(clean.wallpapers == ["disp-1": "/tmp/a.png", "disp-2": "/tmp/b.png"])
        #expect(clean.wallpaperDetail == "a.png, b.png")
    }

    @Test func rememberCurrentFailsWhenNoDisplays() {
        let prefs = InMemoryPreferencesStore()
        let store = makeStore()

        let clean = CleanDesktop(
            domain: "test.wm.\(UUID().uuidString)",
            store: store,
            preferences: prefs,
            readWallpapers: { [:] },
            setWallpaper: { _, _ in }
        )

        if case .success = clean.rememberCurrent() {
            Issue.record("Expected failure when no displays are present")
        }
        #expect(!clean.message.isEmpty)
    }

    @Test func applyImageMissingFileReportsError() {
        let prefs = InMemoryPreferencesStore()
        let store = makeStore()

        let clean = CleanDesktop(
            domain: "test.wm.\(UUID().uuidString)",
            store: store,
            preferences: prefs,
            readWallpapers: { ["disp-1": "/tmp/current.png"] },
            setWallpaper: { _, _ in Issue.record("Should not attempt to set missing file") }
        )

        guard case .failure(let error) = clean.applyImage("/nonexistent/path/missing.png") else {
            Issue.record("Expected failure for missing file")
            return
        }
        #expect(error.message.contains("missing.png"))
    }

    @Test func applyImageAppliesOnlyChangedDisplaysAndRemembers() throws {
        let prefs = InMemoryPreferencesStore()
        let store = makeStore()
        let imagePath = try makeTempImage(named: "clean.png")

        var applied: [(String, String)] = []
        let clean = CleanDesktop(
            domain: "test.wm.\(UUID().uuidString)",
            store: store,
            preferences: prefs,
            readWallpapers: { ["disp-1": imagePath, "disp-2": "/tmp/other.png"] },
            setWallpaper: { uuid, path in applied.append((uuid, path)) }
        )

        if case .failure(let error) = clean.applyImage(imagePath) {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(applied.count == 1)
        #expect(applied.first?.0 == "disp-2")
        #expect(applied.first?.1 == imagePath)
        #expect(clean.wallpapers == ["disp-1": imagePath, "disp-2": imagePath])
    }

    @Test func applyWallpapersReportsMissingFilesAndAppliesValidOnes() throws {
        let prefs = InMemoryPreferencesStore()
        let store = makeStore()
        let validPath = try makeTempImage(named: "valid.png")
        let missingPath = "/nonexistent/dir/gone.png"

        store.set(["disp-1": missingPath, "disp-2": validPath], forKey: CleanDesktop.wallpapersKey)

        var applied: [(String, String)] = []
        let clean = CleanDesktop(
            domain: "test.wm.\(UUID().uuidString)",
            store: store,
            preferences: prefs,
            readWallpapers: { ["disp-1": "/tmp/old1.png", "disp-2": "/tmp/old2.png"] },
            setWallpaper: { uuid, path in applied.append((uuid, path)) }
        )

        guard case .failure(let error) = clean.setEnabled(true) else {
            Issue.record("Expected partial failure message for missing wallpaper")
            return
        }
        #expect(error.message.contains("gone.png"))
        #expect(applied.count == 1)
        #expect(applied.first?.0 == "disp-2")
        #expect(applied.first?.1 == validPath)
        #expect(clean.isOn)
    }

    @Test func applyWallpapersPropagatesSetterError() throws {
        let prefs = InMemoryPreferencesStore()
        let store = makeStore()
        let validPath = try makeTempImage(named: "valid.png")
        store.set(["disp-1": validPath], forKey: CleanDesktop.wallpapersKey)

        let clean = CleanDesktop(
            domain: "test.wm.\(UUID().uuidString)",
            store: store,
            preferences: prefs,
            readWallpapers: { ["disp-1": "/tmp/old.png"] },
            setWallpaper: { _, _ in throw TestError(description: "permission denied") }
        )

        guard case .failure(let error) = clean.applyWallpapers() else {
            Issue.record("Expected failure when wallpaper setter throws")
            return
        }
        #expect(error.message.contains("permission denied"))
    }

    @Test func cfPreferencesIsolatedDomainRoundTrip() {
        let domain = "io.github.chase5ws.baredesk.test.wm.\(UUID().uuidString)"
        cfDomainsToClean.append(domain)
        let store = makeStore()

        let clean = CleanDesktop(
            domain: domain,
            store: store,
            preferences: CFPreferencesStore(),
            readWallpapers: { [:] },
            setWallpaper: { _, _ in }
        )

        #expect(!clean.isOn)
        clean.setEnabled(true)
        #expect(clean.isOn)
        clean.setEnabled(false)
        #expect(!clean.isOn)
    }

    @Test func disableWithoutEnableKeepsUserSettings() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.wm.\(UUID().uuidString)"
        prefs.setBool(true, forKey: "StandardHideDesktopIcons", domain: domain)
        let clean = CleanDesktop(domain: domain, store: makeStore(), preferences: prefs, readWallpapers: { [:] }, setWallpaper: { _, _ in })
        #expect(clean.setEnabled(false) == .success(""))
        #expect(prefs.boolValue(forKey: "StandardHideDesktopIcons", domain: domain) == true)
    }

    @Test func numbersAreNotStoredAsBooleans() {
        let domain = "io.github.chase5ws.baredesk.test.\(UUID().uuidString)"
        let store = CFPreferencesStore()
        defer { cleanupCFPreferencesDomain(domain, keys: ["zero", "one", "flag"]) }
        store.setValue(NSNumber(value: 0.0), forKey: "zero", domain: domain)
        store.setValue(NSNumber(value: 1.0), forKey: "one", domain: domain)
        store.setBool(false, forKey: "flag", domain: domain)
        #expect(store.doubleValue(forKey: "zero", domain: domain) == 0)
        #expect(store.doubleValue(forKey: "one", domain: domain) == 1)
        #expect(store.doubleValue(forKey: "flag", domain: domain) == nil)
        #expect(store.boolValue(forKey: "flag", domain: domain) == false)
    }
}
