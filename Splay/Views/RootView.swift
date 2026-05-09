import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    let manager: JobsManager
    @State private var isHovering = false

    var body: some View {
        ZStack {
            backdrop

            Group {
                if manager.jobs.isEmpty {
                    HeroIdleView(isHovering: isHovering)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    workingView
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .animation(.spring(response: 0.55, dampingFraction: 0.85), value: manager.jobs.isEmpty)

            if isHovering {
                hoverEdge
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dropDestination(for: URL.self) { urls, _ in
            manager.enqueue(urls)
            return true
        } isTargeted: { hovering in
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                isHovering = hovering
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .splayDidPickFiles)) { note in
            if let urls = note.object as? [URL] {
                manager.enqueue(urls)
            }
        }
    }

    // MARK: - Working state

    private var workingView: some View {
        VStack(spacing: 14) {
            DropMorePill(isHovering: isHovering)

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(manager.jobs) { job in
                        ArchiveCard(
                            job: job,
                            onSubmitPassword: { password in
                                manager.submitPassword(password, for: job)
                            },
                            onRemove: {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                    manager.remove(job)
                                }
                            }
                        )
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .opacity.combined(with: .scale(scale: 0.95))
                            )
                        )
                    }
                }
                .padding(.horizontal, 2)
                .padding(.bottom, 16)
            }
            .scrollContentBackground(.hidden)

            footerBar
        }
        .padding(20)
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            statusSummary
            Spacer()
            if manager.jobs.contains(where: { $0.status.isTerminal }) {
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        manager.clearFinished()
                    }
                } label: {
                    Text("Clear finished")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white.opacity(0.55))
            }
        }
    }

    private var statusSummary: some View {
        let total = manager.jobs.count
        let done = manager.jobs.filter { if case .done = $0.status { return true }; return false }.count
        let failed = manager.jobs.filter { if case .failed = $0.status { return true }; return false }.count
        let active = total - done - failed

        return HStack(spacing: 10) {
            Image(systemName: active > 0 ? "circle.dotted" : "checkmark.seal.fill")
                .foregroundStyle(active > 0 ? .white.opacity(0.55) : .green)
                .font(.system(size: 12))
                .symbolEffect(.pulse, isActive: active > 0)

            Text(summaryText(total: total, done: done, failed: failed, active: active))
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.55))
        }
    }

    private func summaryText(total: Int, done: Int, failed: Int, active: Int) -> String {
        if active > 0 {
            return "\(active) extracting · \(done) done"
        }
        if failed > 0 {
            return "\(done) extracted · \(failed) failed"
        }
        return "\(done) extracted"
    }

    // MARK: - Backdrop & hover edge

    private var backdrop: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.06, blue: 0.09),
                    Color(red: 0.11, green: 0.07, blue: 0.13)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color(red: 1.00, green: 0.48, blue: 0.30).opacity(isHovering ? 0.32 : 0.18),
                    .clear
                ],
                center: .center,
                startRadius: 8,
                endRadius: isHovering ? 420 : 320
            )
            .blur(radius: 40)
            .animation(.easeInOut(duration: 0.3), value: isHovering)
        }
        .ignoresSafeArea()
    }

    private var hoverEdge: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Color(red: 1.00, green: 0.55, blue: 0.32).opacity(0.7),
                        Color(red: 1.00, green: 0.78, blue: 0.42).opacity(0.4)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 2
            )
            .padding(8)
            .allowsHitTesting(false)
    }
}

extension Bundle {
    var shortVersion: String {
        infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0"
    }
}

#Preview {
    RootView(manager: JobsManager())
        .frame(width: 720, height: 520)
}
