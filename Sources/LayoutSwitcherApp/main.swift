import AppKit

if CommandLine.arguments.contains("--diagnose") {
    InputSourceManager.printDiagnostics()
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
