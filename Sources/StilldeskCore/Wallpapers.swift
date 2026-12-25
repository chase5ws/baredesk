import AppKit
import CoreGraphics
import Foundation

public enum Wallpapers {
    public static func displayUUID(for displayID: CGDirectDisplayID) -> String {
        guard let cfUUID = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {
            return ""
        }
        return CFUUIDCreateString(nil, cfUUID) as String
    }

    public static func systemWallpapers() -> [String: String] {
        var result: [String: String] = [:]
        for screen in NSScreen.screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
                continue
            }
            let uuid = displayUUID(for: id)
            guard !uuid.isEmpty, let url = NSWorkspace.shared.desktopImageURL(for: screen) else {
                continue
            }
            result[uuid] = url.path
        }
        return result
    }

    public static func applySystemWallpaper(displayUUID: String, path: String) throws {
        guard let screen = NSScreen.screens.first(where: {
            guard let id = $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
                return false
            }
            return self.displayUUID(for: id) == displayUUID
        }) else {
            return
        }
        let options = NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]
        try NSWorkspace.shared.setDesktopImageURL(URL(fileURLWithPath: path), for: screen, options: options)
    }
}
