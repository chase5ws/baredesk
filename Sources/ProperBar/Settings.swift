import AppKit
import ProperBarCore
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

enum Permissions {
    static var accessibility: Bool { AXIsProcessTrusted() }
    static var screenRecording: Bool { CGPreflightScreenCaptureAccess() }

    static func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    static func requestScreenRecording() { CGRequestScreenCaptureAccess() }

    static func openPane(_ anchor: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)")!)
    }
}

enum DockHider {
    private static let dock = "com.apple.dock" as CFString
    private static let backupKey = "dockBackup"

    // The backup doubles as the "ProperBar has hidden the Dock" flag, so repeated calls are no-ops.
    static func apply(_ hide: Bool) {
        let backup = UserDefaults.standard.dictionary(forKey: backupKey)
        if hide, backup == nil {
            var saved: [String: Any] = ["autohide": value("autohide") as? Bool ?? false]
            if let delay = value("autohide-delay") { saved["delay"] = delay }
            UserDefaults.standard.set(saved, forKey: backupKey)
            set("autohide", true)
            set("autohide-delay", 1000.0)
            restartDock()
        } else if !hide, let backup {
            set("autohide", backup["autohide"] ?? false)
            set("autohide-delay", backup["delay"])
            UserDefaults.standard.removeObject(forKey: backupKey)
            restartDock()
        }
    }

    private static func value(_ key: String) -> Any? {
        CFPreferencesCopyAppValue(key as CFString, dock)
    }

    private static func set(_ key: String, _ value: Any?) {
        CFPreferencesSetAppValue(key as CFString, value.map { $0 as AnyObject }, dock)
        CFPreferencesAppSynchronize(dock)
    }

    private static func restartDock() {
        // launchd respawns the Dock, which then reloads its preferences.
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock") {
            if !app.terminate() { app.forceTerminate() }
        }
    }
}

enum SettingsWindow {
    private static var window: NSWindow?

    static func show() {
        PanelPresenter.shared.dismiss(restoreFocus: false)
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            window.title = L("Stilldesk Dock Settings")
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            self.window = window
        }
        if let window {
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.screens[0]
            let area = screen.visibleFrame
            window.setFrameOrigin(CGPoint(x: area.midX - window.frame.width / 2, y: area.midY - window.frame.height / 2))
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @ObservedObject private var prefs = Prefs.shared
    @State private var accessibility = Permissions.accessibility
    @State private var screenRecording = Permissions.screenRecording
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section(L("Permissions")) {
                permission(L("Accessibility"), detail: L("List and switch windows"), granted: accessibility) {
                    Permissions.requestAccessibility()
                    Permissions.openPane("Privacy_Accessibility")
                }
                permission(L("Screen Recording"), detail: L("Window previews"), granted: screenRecording) {
                    Permissions.requestScreenRecording()
                    Permissions.openPane("Privacy_ScreenCapture")
                }
            }

            Section(L("Taskbar")) {
                picker(L("Mode"), $prefs.mode, BarMode.allCases, \.label)
                picker(L("Position"), $prefs.position, BarPosition.allCases, \.label)
                slider(L("Height"), $prefs.barHeight, 28...80)
                Toggle(L("Hide automatically"), isOn: $prefs.autoHide)
            }

            DockThemeSection()

            Section(L("Icon")) {
                picker(L("Style"), $prefs.tileStyle, TileStyle.allCases, \.label)
                slider(L("Icon size"), $prefs.iconSize, 14...48)
                slider(L("Icon padding"), $prefs.tilePadding, 0...20)
                slider(L("Icon spacing"), $prefs.tileSpacing, 0...16)
                if prefs.mode == .taskbar {
                    slider(L("Maximum width"), $prefs.maxTileWidth, Double(Prefs.minTaskbarTileWidth)...360)
                }
                Toggle(L("Highlight on hover"), isOn: $prefs.hoverHighlight)
                Toggle(L("Enlarge on hover"), isOn: $prefs.hoverZoom)
                    .disabled(prefs.mode != .dock)
                DisclosureGroup(L("Indicator and shape")) {
                    picker(L("Indicator"), $prefs.indicatorStyle, IndicatorStyle.allCases, \.label)
                    if prefs.indicatorStyle != .none {
                        slider(L("Thickness"), $prefs.indicatorThickness, 1...8)
                        if prefs.indicatorStyle != .dot {
                            slider(L("Length"), $prefs.indicatorLength, 0.1...1, unit: "%", scale: 100, step: 0.05)
                        }
                        Toggle(L("At the screen edge"), isOn: $prefs.indicatorAtEdge)
                    }
                    slider(L("Corner radius"), $prefs.tileRadius, 0...14)
                }
            }

            Section(L("Launcher")) {
                Picker(L("Icon"), selection: $prefs.launcherSymbol) {
                    ForEach(Prefs.launcherSymbols, id: \.symbol) { item in
                        Label(item.name, systemImage: item.symbol).tag(item.symbol)
                    }
                }
                .disabled(!prefs.launcherImagePath.isEmpty)
                LabeledContent(L("Custom image")) {
                    HStack {
                        if !prefs.launcherImagePath.isEmpty {
                            Text(URL(fileURLWithPath: prefs.launcherImagePath).lastPathComponent)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Button(L("Remove")) { prefs.launcherImagePath = "" }
                        }
                        Button(L("Choose…"), action: chooseLauncherImage)
                    }
                }
                Toggle(L("Follow the icon size"), isOn: $prefs.launcherFollowsIconSize)
            }

            Section(L("Windows")) {
                picker(L("Grouping"), $prefs.grouping, Grouping.allCases, \.label).disabled(prefs.mode == .dock)
                picker(L("Clicking an app with several windows"), $prefs.groupClick, GroupClick.allCases, \.label)
                picker(L("App order"), $prefs.order, AppOrder.allCases, \.label)
                Toggle(L("Keep zoomed windows clear of the bar"), isOn: $prefs.keepWindowsClear)
                    .disabled(prefs.autoHide)
                Toggle(L("Clicking an icon brings its window to this display"), isOn: $prefs.followsClick)
                if prefs.followsClick && !accessibility {
                    permission(L("Needs the Accessibility permission"), detail: L("Without it, clicking only switches to the app and does not move its window"), granted: false) {
                        Permissions.requestAccessibility()
                        Permissions.openPane("Privacy_Accessibility")
                    }
                }
                Toggle(L("Show previews on hover"), isOn: $prefs.showPreviews)
                Toggle(L("Notification badges"), isOn: $prefs.showBadges)
            }

            Section(L("Display")) {
                picker(L("Show on"), $prefs.screenMode, ScreenMode.allCases, \.label)
                if prefs.screenMode == .perScreen {
                    Toggle(L("Full Dock on the display in use (pinned apps, Finder, Trash)"), isOn: $prefs.followsUse)
                }
                if prefs.screenMode == .single {
                    picker(L("Display"), $prefs.singleScreenName, NSScreen.screens.map(\.localizedName), \.self)
                }
                Picker(L("Show notifications on"), selection: $prefs.notificationDisplay) {
                    Text(L("Main display (macOS default)")).tag("")
                    Text(L("The display in use")).tag(NotificationMover.active)
                    ForEach(notificationDisplays, id: \.self) { Text($0).tag($0) }
                }
                .disabled(Notifications.movedByCrewDeck)
                if Notifications.movedByCrewDeck {
                    Text(L("CrewDeck is already moving notifications.")).font(.callout).foregroundStyle(.secondary)
                } else if !prefs.notificationDisplay.isEmpty && !accessibility {
                    permission(L("Needs the Accessibility permission"), detail: L("Without it, notifications stay on the main display"), granted: false) {
                        Permissions.requestAccessibility()
                        Permissions.openPane("Privacy_Accessibility")
                    }
                }
            }

            Section(L("Items")) {
                Toggle(L("Favorites (drop files or folders on the launcher)"), isOn: $prefs.showFavorites)
                Toggle(L("System icons"), isOn: $prefs.showTray)
                Toggle(L("Date and time"), isOn: $prefs.showClock)
                Toggle(L("Show Desktop corner at the end"), isOn: $prefs.showDesktopEdge)
            }

            Section(L("Appearance")) {
                picker(L("Theme"), $prefs.theme, Theme.allCases, \.label)
            }

            Section(L("System")) {
                Toggle(L("Hide the macOS Dock"), isOn: $prefs.hideSystemDock)
                Toggle(L("Open Stilldesk at login"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        _ = try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
            }

            Section {
                Text(L("Hold ⌃ to see each app's CPU and memory. Drag icons to reorder them; drop a file on an icon to open it with that app."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Link("Based on ProperBar by Manuel Landreau (MIT)", destination: URL(string: "https://github.com/manuelLandreau/proper-bar")!)
                    .font(.callout)
                Button(L("Quit Stilldesk Dock")) { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 680)
        // Permissions are granted in System Settings, so coming back to ProperBar is when they can have changed.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            accessibility = Permissions.accessibility
            screenRecording = Permissions.screenRecording
        }
    }

    /// Keeps the saved display in the list while it is unplugged, or the picker would show nothing.
    private var notificationDisplays: [String] {
        let names = NSScreen.screens.dropFirst().map(\.localizedName), saved = prefs.notificationDisplay
        return names + (saved.isEmpty || saved == NotificationMover.active || names.contains(saved) ? [] : [saved])
    }

    private func picker<T: Hashable>(_ title: String, _ selection: Binding<T>, _ cases: [T], _ label: KeyPath<T, String>) -> some View {
        Picker(title, selection: selection) {
            ForEach(cases, id: \.self) { Text($0[keyPath: label]).tag($0) }
        }
    }

    private func chooseLauncherImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        prefs.launcherImagePath = url.path
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                        unit: String = "pt", scale: Double = 1, step: Double = 1) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: range, step: step).frame(width: 160).accessibilityLabel(title)
                Text("\(Int((value.wrappedValue * scale).rounded())) \(unit)")
                    .monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
            }
        }
    }

    private func permission(_ title: String, detail: String, granted: Bool, request: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(granted ? .green : .orange)
            VStack(alignment: .leading) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted { Button(L("Allow…"), action: request) }
        }
    }
}

struct DockThemeSection: View {
    @ObservedObject private var store = ThemeStore.shared
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        let theme = store.theme
        Section(L("Dock background and motion")) {
            LabeledContent(L("Background picture")) {
                HStack {
                    if let path = theme.background.path {
                        if store.picture == nil { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).help(L("This picture cannot be read")) }
                        Text(URL(fileURLWithPath: path).lastPathComponent).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        Button(L("Remove")) { store.edit { $0.background.path = nil } }
                    }
                    Button(L("Choose…"), action: choosePicture)
                }
            }
            if theme.background.path != nil {
                Picker(L("Fit"), selection: binding(\.background.fit)) {
                    Text(L("Fill")).tag(DockTheme.Fit.fill)
                    Text(L("Tile")).tag(DockTheme.Fit.tile)
                }
                slider(L("Picture opacity"), \.background.opacity, 0...1, percent: true)
                slider(L("Blur"), \.background.blur, DockTheme.blurRange, percent: false)
            }
            Toggle(L("Tint"), isOn: Binding(get: { theme.tint != nil }, set: { on in store.edit { $0.tint = on ? "#3B82F6" : nil } }))
            if theme.tint != nil {
                ColorPicker(L("Color"), selection: Binding(get: { color }, set: { setColor($0) }), supportsOpacity: false)
                slider(L("Tint strength"), \.tintOpacity, 0...1, percent: true)
            }
            Toggle(L("Bounce on click"), isOn: binding(\.clickBounce))
            slider(L("Magnification on hover"), \.magnify, 0...1, percent: true)
        }
        .disabled(prefs.mode != .systemDock)
    }

    private var color: Color {
        guard let rgb = store.theme.tint.flatMap(DockTheme.rgb) else { return .blue }
        return Color(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    private func setColor(_ color: Color) {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
        let parts = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        store.edit { $0.tint = String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2]) }
    }

    private func binding<Value>(_ key: WritableKeyPath<DockTheme, Value>) -> Binding<Value> {
        Binding(get: { store.theme[keyPath: key] }, set: { value in store.edit { $0[keyPath: key] = value } })
    }

    private func slider(_ title: String, _ key: WritableKeyPath<DockTheme, Double>, _ range: ClosedRange<Double>, percent: Bool) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: binding(key), in: range).frame(width: 160).accessibilityLabel(title)
                Text(percent ? "\(Int((store.theme[keyPath: key] * 100).rounded())) %" : "\(Int(store.theme[keyPath: key].rounded())) pt")
                    .monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
            }
        }
    }

    private func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        store.edit { $0.background.path = url.resolvingSymlinksInPath().path }
    }
}
