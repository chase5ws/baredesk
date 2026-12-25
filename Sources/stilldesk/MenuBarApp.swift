import AppKit
import StilldeskCore
import ServiceManagement
import UniformTypeIdentifiers

final class MenuBarApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let cleanDesktop = CleanDesktop()
    private let nativeDock = NativeDock()
    private let dock = DockProcess(executable: (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0]))
        .deletingLastPathComponent().appendingPathComponent("stilldesk-dock"))
    private var statusItem: NSStatusItem!
    private var menu: NSMenu!

    private var cleanDesktopItem: NSMenuItem!
    private var hideDockItem: NSMenuItem!
    private var launchAtLoginItem: NSMenuItem!
    private var dockItem: NSMenuItem!

    static func run() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = MenuBarApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "desktopcomputer", accessibilityDescription: "Stilldesk")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Stilldesk"
        }

        menu = NSMenu()
        menu.delegate = self

        cleanDesktopItem = NSMenuItem(title: "Clean Desktop", action: #selector(toggleCleanDesktop), keyEquivalent: "")
        cleanDesktopItem.target = self
        menu.addItem(cleanDesktopItem)

        hideDockItem = NSMenuItem(title: "Hide Dock", action: #selector(toggleHideDock), keyEquivalent: "")
        hideDockItem.target = self
        menu.addItem(hideDockItem)

        dockItem = NSMenuItem(title: "Stilldesk Dock", action: #selector(toggleDock), keyEquivalent: "")
        dockItem.target = self
        dockItem.isHidden = !dock.isAvailable
        menu.addItem(dockItem)

        menu.addItem(.separator())

        let chooseWallpaperItem = NSMenuItem(title: "Choose Wallpaper…", action: #selector(chooseWallpaper), keyEquivalent: "")
        chooseWallpaperItem.target = self
        menu.addItem(chooseWallpaperItem)

        let rememberWallpaperItem = NSMenuItem(title: "Remember Current Wallpaper", action: #selector(rememberCurrentWallpaper), keyEquivalent: "")
        rememberWallpaperItem.target = self
        menu.addItem(rememberWallpaperItem)

        menu.addItem(.separator())

        launchAtLoginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchAtLoginItem.target = self
        menu.addItem(launchAtLoginItem)

        let aboutItem = NSMenuItem(title: "About Stilldesk", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        dock.onChange = { [weak self] in self?.syncMenuStates() }
        do { try dock.startIfEnabled() } catch { showAlert(title: "Stilldesk Dock", message: error.localizedDescription) }
        syncMenuStates()
    }

    func applicationWillTerminate(_ notification: Notification) {
        dock.stop()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        syncMenuStates()
    }

    private func syncMenuStates() {
        cleanDesktop.refresh()
        nativeDock.refresh()
        cleanDesktopItem.state = cleanDesktop.isOn ? .on : .off
        hideDockItem.state = nativeDock.isHidden ? .on : .off
        dockItem.state = dock.isRunning ? .on : .off
        launchAtLoginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func toggleCleanDesktop() {
        let target = !cleanDesktop.isOn
        if case .failure(let error) = cleanDesktop.setEnabled(target) {
            showAlert(title: "Clean Desktop", message: error.message)
        }
        syncMenuStates()
    }

    @objc private func toggleHideDock() {
        let target = !nativeDock.isHidden
        if case .failure(let error) = nativeDock.setHidden(target) {
            showAlert(title: "Hide Dock", message: error.message)
        }
        syncMenuStates()
    }

    @objc private func toggleDock() {
        do { try dock.setEnabled(!dock.isRunning) } catch { showAlert(title: "Stilldesk Dock", message: error.localizedDescription) }
        syncMenuStates()
    }

    @objc private func chooseWallpaper() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if case .failure(let error) = cleanDesktop.applyImage(url.path) {
            showAlert(title: "Choose Wallpaper", message: error.message)
        }
        syncMenuStates()
    }

    @objc private func rememberCurrentWallpaper() {
        if case .failure(let error) = cleanDesktop.rememberCurrent() {
            showAlert(title: "Remember Current Wallpaper", message: error.message)
        }
        syncMenuStates()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            showAlert(title: "Launch at Login", message: error.localizedDescription)
        }
        syncMenuStates()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Stilldesk"
        alert.informativeText = "Version \(StilldeskInfo.version)\nKeep every display desktop clean with one click."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
