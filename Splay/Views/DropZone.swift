import SwiftUI

/// Full-window hero used when no jobs exist.
struct HeroIdleView: View {
    let isHovering: Bool

    @State private var iconBreath: CGFloat = 1.0

    private let supportedFormats = ["RAR", "ZIP", "7Z", "TAR", "GZ", "ISO", "+12"]

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                Circle()
                    .fill(.white.opacity(0.04))
                    .frame(width: 156, height: 156)
                    .overlay(Circle().strokeBorder(.white.opacity(0.06), lineWidth: 1))

                Image(systemName: isHovering ? "arrow.down.circle.fill" : "archivebox.fill")
                    .font(.system(size: 68, weight: .regular))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 1.00, green: 0.55, blue: 0.32),
                                Color(red: 1.00, green: 0.78, blue: 0.42)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .scaleEffect(isHovering ? 1.12 : iconBreath)
                    .shadow(color: .orange.opacity(isHovering ? 0.55 : 0.35), radius: 24, x: 0, y: 8)
                    .contentTransition(.symbolEffect(.replace))
            }

            VStack(spacing: 8) {
                Text("Splay")
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .kerning(-0.5)

                Text(isHovering
                     ? "Release to splay open"
                     : "Drop archives. Watch them splay open.")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
            }

            HStack(spacing: 6) {
                ForEach(supportedFormats, id: \.self) { fmt in
                    Text(fmt)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.06)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 0.5))
                }
            }

            Spacer()

            footer
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                iconBreath = 1.05
            }
        }
    }

    private var footer: some View {
        HStack {
            Text("v\(Bundle.main.shortVersion) · drop a file anywhere on this window")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.35))
            Spacer()
            Button {
                pickFile()
            } label: {
                Label("Choose file…", systemImage: "folder")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.white.opacity(0.55))
            .keyboardShortcut("o")
        }
    }

    private func pickFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.prompt = "Extract"
        if panel.runModal() == .OK {
            NotificationCenter.default.post(name: .splayDidPickFiles, object: panel.urls)
        }
    }
}

/// Compact pill shown at the top of the working state.
struct DropMorePill: View {
    let isHovering: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "tray.and.arrow.down.fill")
                .foregroundStyle(.white.opacity(0.7))
                .font(.system(size: 14))

            VStack(alignment: .leading, spacing: 2) {
                Text("Drop more archives")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                Text("RAR · ZIP · 7Z · TAR · GZ · ISO · and more")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
            }

            Spacer()

            Text("Splay")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    isHovering ? Color.orange.opacity(0.6) : Color.white.opacity(0.08),
                    style: StrokeStyle(lineWidth: isHovering ? 1.5 : 0.5, dash: isHovering ? [] : [4, 4])
                )
        )
        .scaleEffect(isHovering ? 1.015 : 1.0)
        .shadow(color: isHovering ? .orange.opacity(0.18) : .clear, radius: 16)
    }
}

extension Notification.Name {
    static let splayDidPickFiles = Notification.Name("splayDidPickFiles")
}
