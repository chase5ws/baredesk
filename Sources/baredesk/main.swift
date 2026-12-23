import Foundation

let cliArguments = Array(CommandLine.arguments.dropFirst()).filter { !$0.hasPrefix("-psn_") }

if cliArguments.isEmpty {
    MenuBarApp.run()
} else {
    let exitCode = BareDeskCLI.run(arguments: cliArguments)
    exit(exitCode)
}
