// Makes CSV Viewer the default app for CSV and TSV files.
// Usage: swift scripts/set-default-handler.swift [path/to/CSV Viewer.app]
import AppKit
import UniformTypeIdentifiers

let appURL = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1] : "/Applications/CSV Viewer.app")
let workspace = NSWorkspace.shared
let types: [(name: String, type: UTType)] = [
    ("CSV", .commaSeparatedText),
    ("TSV", .tabSeparatedText),
]

Task { @MainActor in
    var failed = false
    for (name, type) in types {
        do {
            try await workspace.setDefaultApplication(at: appURL, toOpen: type)
        } catch {
            FileHandle.standardError.write("Failed to set default app for \(name) files: \(error.localizedDescription)\n".data(using: .utf8)!)
            failed = true
            continue
        }
        let handler = workspace.urlForApplication(toOpen: type)?.path ?? "unknown"
        print("Default app for \(name) files: \(handler)")
        if handler != appURL.path { failed = true }
    }
    exit(failed ? 1 : 0)
}
RunLoop.main.run()
