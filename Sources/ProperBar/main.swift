import AppKit
import ServiceManagement

// For scripts that install the standalone Dock: only the app itself may change its own login item.
if let flag = CommandLine.arguments.first(where: { $0.hasPrefix("--login-item") }) {
    do {
        if flag == "--login-item=on" { try SMAppService.mainApp.register() }
        if flag == "--login-item=off" { try SMAppService.mainApp.unregister() }
    } catch {
        print("login-item error: \(error.localizedDescription)")
    }
    let status = SMAppService.mainApp.status
    print("login-item: \(status == .enabled ? "on" : status == .requiresApproval ? "needs approval" : "off")")
    exit(status == .requiresApproval ? 2 : 0)
}

// NSWorkspace hands our environment to every app we launch: started from a Claude Code shell, we would mark the
// relaunched terminal, and every claude run in it, as a child session with transcript saving off.
for name in ProcessInfo.processInfo.environment.keys where name.hasPrefix("CLAUDE") { unsetenv(name) }

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
HostLink.start()
if !Demo.isOn { ProperBarImport.run() }
app.run()
