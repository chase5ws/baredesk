import CoreFoundation
import Foundation

public enum StilldeskInfo {
    public static let version = "0.2.0"
    public static let bundleIdentifier = "io.github.chase5ws.baredesk"
    public static let defaultStateSuite = "io.github.chase5ws.baredesk.state"
    public static let defaultWindowManagerDomain = "com.apple.WindowManager"
    public static let defaultDockDomain = "com.apple.dock"

    public static let windowManagerDomainEnv = "STILLDESK_WM_DOMAIN"
    public static let dockDomainEnv = "STILLDESK_DOCK_DOMAIN"
    public static let stateSuiteEnv = "STILLDESK_STATE_SUITE"

    public static func envValue(_ key: String, environment: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        guard let value = environment[key], !value.isEmpty else { return nil }
        return value
    }

    public static func resolvedStateSuite(environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        if let override = envValue(stateSuiteEnv, environment: environment) {
            return override
        }
        return defaultStateSuite
    }

    public static func makeStateStore(environment: [String: String] = ProcessInfo.processInfo.environment) -> UserDefaults {
        let suite = resolvedStateSuite(environment: environment)
        return UserDefaults(suiteName: suite) ?? .standard
    }
}

public protocol PreferencesStore {
    func value(forKey key: String, domain: String) -> Any?
    func setValue(_ value: Any?, forKey key: String, domain: String)
    func synchronize(domain: String)
}

public extension PreferencesStore {
    func boolValue(forKey key: String, domain: String) -> Bool? {
        guard let raw = value(forKey: key, domain: domain) else { return nil }
        if let boolVal = raw as? Bool { return boolVal }
        if let number = raw as? NSNumber { return number.boolValue }
        return nil
    }

    func doubleValue(forKey key: String, domain: String) -> Double? {
        guard let raw = value(forKey: key, domain: domain) else { return nil }
        if CFGetTypeID(raw as CFTypeRef) == CFBooleanGetTypeID() { return nil }
        if let doubleVal = raw as? Double { return doubleVal }
        if let number = raw as? NSNumber { return number.doubleValue }
        return nil
    }

    func setBool(_ value: Bool?, forKey key: String, domain: String) {
        if let value {
            setValue(value ? kCFBooleanTrue : kCFBooleanFalse, forKey: key, domain: domain)
        } else {
            setValue(nil, forKey: key, domain: domain)
        }
    }
}

public struct CFPreferencesStore: PreferencesStore {
    public init() {}

    public func value(forKey key: String, domain: String) -> Any? {
        CFPreferencesCopyAppValue(key as CFString, domain as CFString)
    }

    public func setValue(_ value: Any?, forKey key: String, domain: String) {
        CFPreferencesSetAppValue(key as CFString, value as CFPropertyList?, domain as CFString)
    }

    public func synchronize(domain: String) {
        CFPreferencesAppSynchronize(domain as CFString)
    }
}
