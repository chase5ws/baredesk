import StilldeskCore
import Foundation
import Testing

@Suite("NativeDock")
final class NativeDockTests {
    private var suitesToClean: [String] = []
    private var cfDomainsToClean: [String] = []

    deinit {
        for suite in suitesToClean {
            cleanupIsolatedDefaults(suiteName: suite)
        }
        for domain in cfDomainsToClean {
            cleanupCFPreferencesDomain(domain, keys: NativeDock.keys)
        }
    }

    private func makeStore() -> UserDefaults {
        let (suite, defaults) = makeIsolatedDefaults()
        suitesToClean.append(suite)
        return defaults
    }

    @Test func hideBacksUpAndShowRestoresPreviousValues() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.dock.\(UUID().uuidString)"
        let store = makeStore()

        prefs.setBool(false, forKey: NativeDock.autohideKey, domain: domain)
        prefs.setValue(NSNumber(value: 0.2), forKey: NativeDock.delayKey, domain: domain)

        var restartCount = 0
        let dock = NativeDock(
            domain: domain,
            store: store,
            preferences: prefs,
            restart: {
                restartCount += 1
                return true
            }
        )

        #expect(!dock.isHidden)

        if case .failure(let error) = dock.setHidden(true) {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(dock.isHidden)
        #expect(restartCount == 1)
        #expect(prefs.boolValue(forKey: NativeDock.autohideKey, domain: domain) == true)
        #expect(prefs.doubleValue(forKey: NativeDock.delayKey, domain: domain) == 100000.0)
        #expect(prefs.doubleValue(forKey: NativeDock.modifierKey, domain: domain) == 0.0)

        if case .failure(let error) = dock.setHidden(false) {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(!dock.isHidden)
        #expect(restartCount == 2)
        #expect(prefs.boolValue(forKey: NativeDock.autohideKey, domain: domain) == false)
        let restoredDelay = prefs.doubleValue(forKey: NativeDock.delayKey, domain: domain) ?? -1
        #expect(abs(restoredDelay - 0.2) < 0.0001)
        #expect(prefs.value(forKey: NativeDock.modifierKey, domain: domain) == nil)
        #expect(store.dictionary(forKey: NativeDock.previousKey) == nil)
    }

    @Test func repeatedHideDoesNotOverwriteBackupOrRestart() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.dock.\(UUID().uuidString)"
        let store = makeStore()

        prefs.setBool(false, forKey: NativeDock.autohideKey, domain: domain)

        var restartCount = 0
        let dock = NativeDock(
            domain: domain,
            store: store,
            preferences: prefs,
            restart: {
                restartCount += 1
                return true
            }
        )

        dock.setHidden(true)
        dock.setHidden(true)

        #expect(restartCount == 1)
        let backup = store.dictionary(forKey: NativeDock.previousKey)
        #expect(backup?[NativeDock.autohideKey] as? Bool == false)
        #expect(backup?[NativeDock.delayKey] == nil)
    }

    @Test func showWhenAlreadyVisibleIsNoOp() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.dock.\(UUID().uuidString)"
        let store = makeStore()

        var restartCount = 0
        let dock = NativeDock(
            domain: domain,
            store: store,
            preferences: prefs,
            restart: {
                restartCount += 1
                return true
            }
        )

        #expect(!dock.isHidden)
        if case .failure(let error) = dock.setHidden(false) {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(restartCount == 0)
    }

    @Test func isHiddenRequiresAutohideAndLargeDelay() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.dock.\(UUID().uuidString)"
        let store = makeStore()

        let dock = NativeDock(
            domain: domain,
            store: store,
            preferences: prefs,
            restart: { true }
        )

        prefs.setBool(true, forKey: NativeDock.autohideKey, domain: domain)
        prefs.setValue(NSNumber(value: 0.5), forKey: NativeDock.delayKey, domain: domain)
        #expect(!dock.isHidden)

        prefs.setBool(true, forKey: NativeDock.delayKey, domain: domain)
        #expect(!dock.isHidden)

        prefs.setValue(NSNumber(value: 1000.0), forKey: NativeDock.delayKey, domain: domain)
        #expect(dock.isHidden)
    }

    @Test func restartFailureIsReported() {
        let prefs = InMemoryPreferencesStore()
        let domain = "test.dock.\(UUID().uuidString)"
        let store = makeStore()

        let dock = NativeDock(
            domain: domain,
            store: store,
            preferences: prefs,
            restart: { false }
        )

        guard case .failure(let hideError) = dock.setHidden(true) else {
            Issue.record("Expected failure when restart returns false")
            return
        }
        #expect(!hideError.message.isEmpty)
        #expect(dock.message == hideError.message)

        guard case .failure(let showError) = dock.setHidden(false) else {
            Issue.record("Expected failure when restart returns false on show")
            return
        }
        #expect(!showError.message.isEmpty)
    }

    @Test func envDockDomainSkipsKillallDockAndIsolatesCFPreferences() {
        let domain = "io.github.chase5ws.baredesk.test.dock.\(UUID().uuidString)"
        cfDomainsToClean.append(domain)
        let store = makeStore()

        let dock = NativeDock(
            store: store,
            preferences: CFPreferencesStore(),
            environment: [StilldeskInfo.dockDomainEnv: domain]
        )

        #expect(dock.domain == domain)
        #expect(!dock.isHidden)

        if case .failure(let error) = dock.setHidden(true) {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(dock.isHidden)

        if case .failure(let error) = dock.setHidden(false) {
            Issue.record("Unexpected failure: \(error.message)")
        }
        #expect(!dock.isHidden)
    }
}
