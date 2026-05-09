import SwiftUI
import AppKit

struct ArchiveCard: View {
    let job: ArchiveJob
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            formatChip
            details
            Spacer(minLength: 12)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.06), lineWidth: 0.5)
        )
        .overlay(haloOverlay)
        .shadow(color: .black.opacity(0.25), radius: 14, x: 0, y: 6)
    }

    // MARK: - Pieces

    private var formatChip: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(formatColor.opacity(0.18))
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(formatColor.opacity(0.35), lineWidth: 0.8)
            Text(job.formatLabel)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(formatColor)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.horizontal, 4)
        }
        .frame(width: 56, height: 56)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(job.displayName)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.95))
                .lineLimit(1)
                .truncationMode(.middle)

            statusLine
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        switch job.status {
        case .queued:
            Text("Queued · \(job.formattedSize)")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.45))

        case .extracting:
            HStack(spacing: 6) {
                Text(progressText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
                ProgressView(value: job.progress)
                    .progressViewStyle(.linear)
                    .tint(formatColor)
                    .frame(width: 110, height: 4)
            }

        case .done:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green.opacity(0.85))
                    .font(.system(size: 11))
                Text(doneSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
            }

        case .failed(let msg):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange.opacity(0.9))
                    .font(.system(size: 11))
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(msg)
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch job.status {
        case .queued, .extracting:
            ProgressView()
                .controlSize(.small)
                .tint(.white)

        case .done:
            HStack(spacing: 8) {
                Button {
                    if let url = job.extractedURL {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                } label: {
                    Label("Show", systemImage: "arrow.up.forward.app")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white.opacity(0.85))

                closeButton
            }

        case .failed:
            HStack(spacing: 8) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([job.sourceURL])
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.white.opacity(0.7))
                .help("Reveal source archive")

                closeButton
            }
        }
    }

    private var closeButton: some View {
        Button(action: onRemove) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.45))
                .frame(width: 22, height: 22)
                .background(Circle().fill(.white.opacity(0.06)))
        }
        .buttonStyle(.plain)
        .help("Remove from list")
    }

    @ViewBuilder
    private var haloOverlay: some View {
        if case .done = job.status {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.green.opacity(0.25), lineWidth: 1)
                .shadow(color: .green.opacity(0.12), radius: 12)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Helpers

    private var progressText: String {
        if let total = job.totalFiles, total > 0 {
            return "\(job.filesProcessed)/\(total)"
        }
        return job.filesProcessed > 0 ? "\(job.filesProcessed) files" : "Reading…"
    }

    private var doneSummary: String {
        let elapsed = job.elapsedSeconds.map { String(format: "%.1fs", $0) } ?? ""
        let count = job.filesProcessed
        if count > 0, !elapsed.isEmpty {
            return "\(count) files · \(elapsed)"
        } else if !elapsed.isEmpty {
            return "Done in \(elapsed)"
        } else {
            return "Done"
        }
    }

    private var formatColor: Color {
        switch job.formatLabel {
        case "RAR": return Color(red: 1.00, green: 0.55, blue: 0.32)
        case "ZIP": return Color(red: 0.40, green: 0.70, blue: 1.00)
        case "7Z":  return Color(red: 0.78, green: 0.55, blue: 1.00)
        case "TAR", "GZ", "BZ2", "XZ", "TGZ": return Color(red: 0.45, green: 0.85, blue: 0.55)
        case "ISO", "DMG": return Color(red: 0.65, green: 0.70, blue: 0.78)
        default: return Color(red: 1.00, green: 0.45, blue: 0.65)
        }
    }
}
