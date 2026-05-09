import AppKit

/// Bridges AppKit lifecycle events that SwiftUI's @main App can't reach directly.
/// Receives `Open With → Splay` invocations from Finder and routes them to the shared JobsManager.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            JobsManager.shared.enqueue(urls)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep app alive while extractions are running.
        !JobsManager.shared.hasActive
    }
}
