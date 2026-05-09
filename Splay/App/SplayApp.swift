import SwiftUI

@main
struct SplayApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Splay", id: "main") {
            RootView(manager: JobsManager.shared)
                .frame(minWidth: 560, minHeight: 420)
                .frame(idealWidth: 720, idealHeight: 520)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .help) {
                Link("Splay on the web", destination: URL(string: "https://splay.app")!)
            }
        }

        Settings {
            SettingsView()
        }
    }
}
