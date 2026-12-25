import Foundation

public final class NativeDock {
    public static let autohideKey = "autohide"
    public static let delayKey = "autohide-delay"
    public static let modifierKey = "autohide-time-modifier"
    public static let keys = [autohideKey, delayKey, modifierKey]
    public static let previousKey = "nativeDock.previous"

    public let domain: String
    public let store: UserDefaults
    private let preferences: PreferencesStore
    private let restart: () -> Bool

    public private(set) var message: String = ""

    public init(
        domain: String? = nil,
        store: UserDefaults? = nil,
        preferences: PreferencesStore = CFPreferencesStore(),
        environment: [String: String] = ProcessInfo.processInfo.environment,
        restart: (() -> Bool)? = nil
    ) {
        let envDockDomain = StilldeskInfo.envValue(StilldeskInfo.dockDomainEnv, environment: environment)
        let resolvedDomain = domain ?? envDockDomain ?? StilldeskInfo.defaultDockDomain
        self.domain = resolvedDomain
        self.store = store ?? StilldeskInfo.makeStateStore(environment: environment)
        self.preferences = preferences
        if let restart {
            self.restart = restart
        } else if envDockDomain != nil || resolvedDomain != StilldeskInfo.defaultDockDomain {
            self.restart = { true }
        } else {
            self.restart = NativeDock.restartDock
        }
        refresh()
    }

    public var isHidden: Bool {
        preferences.synchronize(domain: domain)
        guard preferences.boolValue(forKey: Self.autohideKey, domain: domain) == true else { return false }
        guard let delay = preferences.doubleValue(forKey: Self.delayKey, domain: domain) else { return false }
        return delay >= 1000
    }

    public func refresh() {
        preferences.synchronize(domain: domain)
    }

    @discardableResult
    public func setHidden(_ hide: Bool) -> Result<String, StilldeskError> {
        if hide {
            guard !isHidden else { return .success("") }
            var prev: [String: Any] = [:]
            for key in Self.keys {
                if let raw = preferences.value(forKey: key, domain: domain) {
                    prev[key] = raw
                }
            }
            store.set(prev, forKey: Self.previousKey)
            preferences.setBool(true, forKey: Self.autohideKey, domain: domain)
            preferences.setValue(NSNumber(value: 100000.0), forKey: Self.delayKey, domain: domain)
            preferences.setValue(NSNumber(value: 0.0), forKey: Self.modifierKey, domain: domain)
            preferences.synchronize(domain: domain)
            if restart() {
                message = ""
                return .success("")
            } else {
                let err = "Preferences saved, but Dock failed to restart."
                message = err
                return .failure(StilldeskError(err))
            }
        } else {
            guard isHidden else { return .success("") }
            let prev = store.dictionary(forKey: Self.previousKey)
            for key in Self.keys {
                if let val = prev?[key] {
                    preferences.setValue(val, forKey: key, domain: domain)
                } else {
                    preferences.setValue(nil, forKey: key, domain: domain)
                }
            }
            preferences.synchronize(domain: domain)
            store.removeObject(forKey: Self.previousKey)
            if restart() {
                message = ""
                return .success("")
            } else {
                let err = "Preferences saved, but Dock failed to restart."
                message = err
                return .failure(StilldeskError(err))
            }
        }
    }

    public static func restartDock() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["Dock"]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}
