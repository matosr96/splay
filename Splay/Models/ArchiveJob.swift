import Foundation
import Observation

@MainActor
@Observable
final class ArchiveJob: Identifiable {
    let id = UUID()
    let sourceURL: URL
    let sourceSize: Int64
    let formatLabel: String

    var status: Status = .queued
    var progress: Double = 0
    var filesProcessed: Int = 0
    var totalFiles: Int?
    var extractedURL: URL?
    var startedAt: Date?
    var finishedAt: Date?

    /// Last password attempted. Cleared on success.
    var lastPasswordAttempt: String?
    /// Error from the last password attempt (e.g. "Wrong password"), if any.
    var passwordError: String?

    init(sourceURL: URL) {
        self.sourceURL = sourceURL

        let attrs = try? sourceURL.resourceValues(forKeys: [.fileSizeKey])
        self.sourceSize = Int64(attrs?.fileSize ?? 0)

        self.formatLabel = Self.label(for: sourceURL)
    }

    enum Status: Equatable {
        case queued
        case extracting
        case passwordRequired
        case done
        case failed(String)

        var isTerminal: Bool {
            switch self {
            case .done, .failed: return true
            default: return false
            }
        }

        var isWaitingForUser: Bool {
            if case .passwordRequired = self { return true }
            return false
        }
    }

    var displayName: String {
        sourceURL.lastPathComponent
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sourceSize, countStyle: .file)
    }

    var elapsedSeconds: TimeInterval? {
        guard let startedAt else { return nil }
        return (finishedAt ?? Date()).timeIntervalSince(startedAt)
    }

    private static func label(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "rar": return "RAR"
        case "zip": return "ZIP"
        case "7z": return "7Z"
        case "tar": return "TAR"
        case "gz", "tgz": return "GZ"
        case "bz2", "tbz", "tbz2": return "BZ2"
        case "xz", "txz": return "XZ"
        case "iso": return "ISO"
        case "cab": return "CAB"
        case "lzh", "lha": return "LZH"
        case "arj": return "ARJ"
        case "ace": return "ACE"
        case "sit", "sitx": return "SIT"
        case "dmg": return "DMG"
        default: return ext.isEmpty ? "FILE" : ext.uppercased()
        }
    }
}
