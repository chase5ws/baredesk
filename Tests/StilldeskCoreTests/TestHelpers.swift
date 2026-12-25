import StilldeskCore
import Foundation

final class InMemoryPreferencesStore: PreferencesStore {
    private var storage: [String: [String: Any]] = [:]

    func value(forKey key: String, domain: String) -> Any? {
        storage[domain]?[key]
    }

    func setValue(_ value: Any?, forKey key: String, domain: String) {
        var domainMap = storage[domain] ?? [:]
        if let value {
            domainMap[key] = value
        } else {
            domainMap.removeValue(forKey: key)
        }
        storage[domain] = domainMap
    }

    func synchronize(domain: String) {}
}

struct TestError: LocalizedError {
    let description: String
    var errorDescription: String? { description }
}

func makeIsolatedDefaults() -> (suiteName: String, defaults: UserDefaults) {
    let suiteName = "io.github.chase5ws.baredesk.test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    return (suiteName, defaults)
}

func cleanupIsolatedDefaults(suiteName: String) {
    UserDefaults.standard.removePersistentDomain(forName: suiteName)
    removePreferencesFile(suiteName)
}

func cleanupCFPreferencesDomain(_ domain: String, keys: [String]) {
    let store = CFPreferencesStore()
    for key in keys {
        store.setValue(nil, forKey: key, domain: domain)
    }
    store.synchronize(domain: domain)
    removePreferencesFile(domain)
}

private func removePreferencesFile(_ domain: String) {
    let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Preferences/\(domain).plist")
    try? FileManager.default.removeItem(at: file)
}
