import StilldeskCore
import Foundation

enum StilldeskCLI {
    private struct StatusJSON: Encodable {
        let clean: Bool
        let dockHidden: Bool
        let wallpapers: Int
        let version: String
    }

    static let usageText = """
    Usage: stilldesk <command> [options]

    Commands:
      status [--json]             Show current Clean Desktop, Dock, and wallpaper status
      clean on|off                Enable or disable Clean Desktop mode
      dock hide|show              Hide or restore the macOS Dock
      wallpaper remember          Remember current wallpapers for all displays
      wallpaper set <path>        Set and remember a wallpaper image for all displays
      --help, -h                  Show this help message
      --version, -v               Show version

    Run with no arguments to start the menu bar app.
    """

    static func run(
        arguments: [String],
        cleanDesktop: CleanDesktop = CleanDesktop(),
        nativeDock: NativeDock = NativeDock()
    ) -> Int32 {
        guard let command = arguments.first else {
            writeError(usageText)
            return 2
        }

        switch command {
        case "--help", "-h", "help":
            if arguments.count > 1 {
                return usageError("Unexpected argument: \(arguments[1])")
            }
            print(usageText)
            return 0

        case "--version", "-v":
            if arguments.count > 1 {
                return usageError("Unexpected argument: \(arguments[1])")
            }
            print(StilldeskInfo.version)
            return 0

        case "status":
            return runStatus(args: Array(arguments.dropFirst()), cleanDesktop: cleanDesktop, nativeDock: nativeDock)

        case "clean":
            return runClean(args: Array(arguments.dropFirst()), cleanDesktop: cleanDesktop)

        case "dock":
            return runDock(args: Array(arguments.dropFirst()), nativeDock: nativeDock)

        case "wallpaper":
            return runWallpaper(args: Array(arguments.dropFirst()), cleanDesktop: cleanDesktop)

        default:
            return usageError("Unknown command: \(command)")
        }
    }

    private static func runStatus(args: [String], cleanDesktop: CleanDesktop, nativeDock: NativeDock) -> Int32 {
        let jsonOutput: Bool
        switch args.count {
        case 0:
            jsonOutput = false
        case 1 where args[0] == "--json":
            jsonOutput = true
        default:
            return usageError("Invalid arguments for status. Usage: stilldesk status [--json]")
        }

        cleanDesktop.refresh()
        nativeDock.refresh()

        let clean = cleanDesktop.isOn
        let dockHidden = nativeDock.isHidden
        let wallpaperCount = cleanDesktop.wallpapers.count

        if jsonOutput {
            let payload = StatusJSON(
                clean: clean,
                dockHidden: dockHidden,
                wallpapers: wallpaperCount,
                version: StilldeskInfo.version
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            guard let data = try? encoder.encode(payload),
                  let text = String(data: data, encoding: .utf8) else {
                writeError("Failed to encode JSON status.")
                return 1
            }
            print(text)
        } else {
            print("Clean Desktop: \(clean ? "on" : "off")")
            print("Hide Dock: \(dockHidden ? "hidden" : "visible")")
            print("Wallpapers: \(wallpaperCount)")
            print("Version: \(StilldeskInfo.version)")
        }
        return 0
    }

    private static func runClean(args: [String], cleanDesktop: CleanDesktop) -> Int32 {
        guard args.count == 1 else {
            return usageError("Usage: stilldesk clean on|off")
        }
        let enable: Bool
        switch args[0] {
        case "on":
            enable = true
        case "off":
            enable = false
        default:
            return usageError("Invalid argument '\(args[0])'. Usage: stilldesk clean on|off")
        }

        switch cleanDesktop.setEnabled(enable) {
        case .success(let msg):
            if !msg.isEmpty { print(msg) }
            return 0
        case .failure(let error):
            writeError(error.message)
            return 1
        }
    }

    private static func runDock(args: [String], nativeDock: NativeDock) -> Int32 {
        guard args.count == 1 else {
            return usageError("Usage: stilldesk dock hide|show")
        }
        let hide: Bool
        switch args[0] {
        case "hide":
            hide = true
        case "show":
            hide = false
        default:
            return usageError("Invalid argument '\(args[0])'. Usage: stilldesk dock hide|show")
        }

        switch nativeDock.setHidden(hide) {
        case .success(let msg):
            if !msg.isEmpty { print(msg) }
            return 0
        case .failure(let error):
            writeError(error.message)
            return 1
        }
    }

    private static func runWallpaper(args: [String], cleanDesktop: CleanDesktop) -> Int32 {
        guard let subcommand = args.first else {
            return usageError("Usage: stilldesk wallpaper remember|set <path>")
        }
        switch subcommand {
        case "remember":
            guard args.count == 1 else {
                return usageError("Usage: stilldesk wallpaper remember")
            }
            switch cleanDesktop.rememberCurrent() {
            case .success(let msg):
                if !msg.isEmpty { print(msg) }
                return 0
            case .failure(let error):
                writeError(error.message)
                return 1
            }

        case "set":
            guard args.count == 2 else {
                return usageError("Usage: stilldesk wallpaper set <path>")
            }
            let path = (args[1] as NSString).expandingTildeInPath
            let absolutePath = URL(fileURLWithPath: path).standardizedFileURL.path
            switch cleanDesktop.applyImage(absolutePath) {
            case .success(let msg):
                if !msg.isEmpty { print(msg) }
                return 0
            case .failure(let error):
                writeError(error.message)
                return 1
            }

        default:
            return usageError("Unknown wallpaper subcommand '\(subcommand)'. Usage: stilldesk wallpaper remember|set <path>")
        }
    }

    private static func usageError(_ message: String) -> Int32 {
        writeError(message)
        return 2
    }

    private static func writeError(_ message: String) {
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }
}
