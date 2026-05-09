import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 460, height: 280)
    }

    private var generalTab: some View {
        Form {
            Section("Extraction") {
                Text("Settings will live here.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

#Preview {
    SettingsView()
}
