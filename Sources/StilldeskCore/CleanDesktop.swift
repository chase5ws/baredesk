import Foundation

public struct StilldeskError: LocalizedError, Equatable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var errorDescription: String? {
        message
    }
}

public final class CleanDesktop {
    public static let keys = ["StandardHideDesktopIcons", "StandardHideWidgets", "StageManagerHideWidgets"]
    public static let previousKey = "cleanDesktop.previous"
    public static let wallpapersKey = "cleanDesktop.wallpapers"

    public let domain: String
    public let store: UserDefaults
    private let preferences: PreferencesStore
    private let readWallpapers: () -> [String: String]
    private let setWallpaper: (String, String) throws -> Void

    public private(set) var wallpapers: [String: String] = [:]
    public private(set) var message: String = ""

    public init(
        domain: String? = nil,
        store: UserDefaults? = nil,
        preferences: PreferencesStore = CFPreferencesStore(),
        environment: [String: String] = ProcessInfo.processInfo.environment,
        readWallpapers: @escaping () -> [String: String] = Wallpapers.systemWallpapers,
        setWallpaper: @escaping (String, String) throws -> Void = Wallpapers.applySystemWallpaper
    ) {
        self.domain = domain
            ?? StilldeskInfo.envValue(StilldeskInfo.windowManagerDomainEnv, environment: environment)
            ?? StilldeskInfo.defaultWindowManagerDomain
        self.store = store ?? StilldeskInfo.makeStateStore(environment: environment)
        self.preferences = preferences
        self.readWallpapers = readWallpapers
        self.setWallpaper = setWallpaper
        refresh()
    }

    public var isOn: Bool {
        preferences.synchronize(domain: domain)
        return Self.keys.allSatisfy { preferences.boolValue(forKey: $0, domain: domain) == true }
    }

    public var wallpaperDetail: String {
        if wallpapers.isEmpty { return "Not remembered" }
        var seen: Set<String> = []
        let names = wallpapers.values
            .map { ($0 as NSString).lastPathComponent }
            .sorted()
            .filter { seen.insert($0).inserted }
        return names.joined(separator: ", ")
    }

    public func refresh() {
        preferences.synchronize(domain: domain)
        wallpapers = store.dictionary(forKey: Self.wallpapersKey) as? [String: String] ?? [:]
    }

    @discardableResult
    public func setEnabled(_ on: Bool) -> Result<String, StilldeskError> {
        if on {
            if !isOn {
                var prev: [String: String] = [:]
                for key in Self.keys {
                    switch preferences.boolValue(forKey: key, domain: domain) {
                    case true?: prev[key] = "true"
                    case false?: prev[key] = "false"
                    case nil: prev[key] = "unset"
                    }
                }
                store.set(prev, forKey: Self.previousKey)
                for key in Self.keys {
                    preferences.setBool(true, forKey: key, domain: domain)
                }
                preferences.synchronize(domain: domain)
            }
            return applyWallpapers()
        } else {
            let prev = store.dictionary(forKey: Self.previousKey) as? [String: String]
            guard isOn || prev != nil else { return .success("") }
            for key in Self.keys {
                switch prev?[key] {
                case "true"?: preferences.setBool(true, forKey: key, domain: domain)
                case "false"?: preferences.setBool(false, forKey: key, domain: domain)
                default: preferences.setBool(nil, forKey: key, domain: domain)
                }
            }
            preferences.synchronize(domain: domain)
            store.removeObject(forKey: Self.previousKey)
            message = ""
            return .success("")
        }
    }

    @discardableResult
    public func rememberCurrent() -> Result<String, StilldeskError> {
        let current = readWallpapers()
        if current.isEmpty {
            let err = "Could not read current wallpapers."
            message = err
            return .failure(StilldeskError(err))
        }
        store.set(current, forKey: Self.wallpapersKey)
        wallpapers = current
        let ok = "Remembered wallpapers for \(current.count) display(s)."
        message = ok
        return .success(ok)
    }

    @discardableResult
    public func applyImage(_ path: String) -> Result<String, StilldeskError> {
        guard FileManager.default.fileExists(atPath: path) else {
            let err = "Wallpaper file not found: \((path as NSString).lastPathComponent)"
            message = err
            return .failure(StilldeskError(err))
        }
        let current = readWallpapers()
        if current.isEmpty {
            let err = "No displays found."
            message = err
            return .failure(StilldeskError(err))
        }
        var saved = store.dictionary(forKey: Self.wallpapersKey) as? [String: String] ?? [:]
        var errors: [String] = []
        for (uuid, existing) in current {
            if existing == path {
                saved[uuid] = path
                continue
            }
            do {
                try setWallpaper(uuid, path)
                saved[uuid] = path
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        if !errors.isEmpty {
            let err = "Failed to set wallpaper: \(errors.joined(separator: "; "))"
            message = err
            return .failure(StilldeskError(err))
        }
        store.set(saved, forKey: Self.wallpapersKey)
        wallpapers = saved
        let ok = "Applied and remembered: \((path as NSString).lastPathComponent)"
        message = ok
        return .success(ok)
    }

    @discardableResult
    public func applyWallpapers() -> Result<String, StilldeskError> {
        wallpapers = store.dictionary(forKey: Self.wallpapersKey) as? [String: String] ?? [:]
        if wallpapers.isEmpty {
            message = ""
            return .success("")
        }
        let current = readWallpapers()
        var missing: [String] = []
        var errors: [String] = []
        for (uuid, path) in wallpapers.sorted(by: { $0.key < $1.key }) {
            if !FileManager.default.fileExists(atPath: path) {
                missing.append((path as NSString).lastPathComponent)
                continue
            }
            if current[uuid] == path { continue }
            do {
                try setWallpaper(uuid, path)
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        var parts: [String] = []
        if !missing.isEmpty {
            parts.append("Wallpaper file not found, skipped: \(missing.joined(separator: ", "))")
        }
        if !errors.isEmpty {
            parts.append("Failed to set wallpaper: \(errors.joined(separator: "; "))")
        }
        message = parts.joined(separator: "; ")
        if !parts.isEmpty {
            return .failure(StilldeskError(message))
        }
        return .success("")
    }
}
