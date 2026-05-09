import Foundation

enum Extractor {
    enum Event {
        case fileExtracted
        case completed(outputDirectory: URL)
    }

    struct Failure: Error {
        let message: String
    }

    /// Returns total entry count via `lsar`. Best-effort — returns nil on parse failure.
    static func countFiles(in archive: URL) async -> Int? {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = BinaryLocator.lsar
            process.arguments = [archive.path]

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()

            process.terminationHandler = { _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                guard let output = String(data: data, encoding: .utf8) else {
                    continuation.resume(returning: nil); return
                }
                // Plain `lsar archive` output: line 1 is "<name>: <format>", remaining lines list entries.
                let lines = output.split(separator: "\n", omittingEmptySubsequences: true)
                let count = max(0, lines.count - 1)
                continuation.resume(returning: count > 0 ? count : nil)
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }

    /// Runs `unar` and yields events as files are extracted. Output goes to the archive's parent folder.
    static func extract(archive: URL) -> AsyncThrowingStream<Event, Error> {
        AsyncThrowingStream { continuation in
            let process = Process()
            process.executableURL = BinaryLocator.unar

            let outputDir = archive.deletingLastPathComponent()
            process.arguments = [
                "-o", outputDir.path,
                "-f",                  // overwrite existing files
                archive.path
            ]

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            // Capture stderr fully so we can report failures.
            let stderrBox = MutableBox(Data())
            stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                if !chunk.isEmpty {
                    stderrBox.value.append(chunk)
                }
            }

            // Stream stdout line by line.
            let stdoutBuffer = MutableBox(Data())
            let resultPathBox = MutableBox<String?>(nil)
            stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty else { return }
                stdoutBuffer.value.append(chunk)

                while let nl = stdoutBuffer.value.firstIndex(of: 0x0A) {
                    let lineData = stdoutBuffer.value.subdata(in: stdoutBuffer.value.startIndex..<nl)
                    stdoutBuffer.value.removeSubrange(stdoutBuffer.value.startIndex...nl)
                    guard let line = String(data: lineData, encoding: .utf8) else { continue }

                    if line.hasSuffix("OK.") || line.contains("... OK") {
                        continuation.yield(.fileExtracted)
                    }

                    if let path = parseSuccessLine(line) {
                        resultPathBox.value = path
                    }
                }
            }

            process.terminationHandler = { proc in
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                stderrPipe.fileHandleForReading.readabilityHandler = nil

                if proc.terminationStatus == 0 {
                    let resolved: URL
                    if let path = resultPathBox.value {
                        if path.hasPrefix("/") {
                            resolved = URL(fileURLWithPath: path)
                        } else {
                            resolved = outputDir.appendingPathComponent(path)
                        }
                    } else {
                        resolved = outputDir
                    }
                    continuation.yield(.completed(outputDirectory: resolved))
                    continuation.finish()
                } else {
                    let stderr = String(data: stderrBox.value, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let message = stderr.isEmpty
                        ? "Extraction failed (exit code \(proc.terminationStatus))"
                        : stderr.split(separator: "\n").last.map(String.init) ?? stderr
                    continuation.finish(throwing: Failure(message: message))
                }
            }

            do {
                try process.run()
            } catch {
                continuation.finish(throwing: Failure(message: error.localizedDescription))
            }
        }
    }

    /// Parses lines like: `Successfully extracted to "Some Folder".`
    private static func parseSuccessLine(_ line: String) -> String? {
        let prefix = "Successfully extracted to \""
        guard line.hasPrefix(prefix) else { return nil }
        let rest = line.dropFirst(prefix.count)
        guard let endIndex = rest.range(of: "\".", options: .backwards)?.lowerBound else { return nil }
        return String(rest[rest.startIndex..<endIndex])
    }
}

/// Mutable reference box. `@unchecked Sendable` because Foundation's pipe/process
/// handler closures are typed `@Sendable`. Access is effectively serialized via the
/// GCD queues Foundation uses for I/O readability and process termination.
private final class MutableBox<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) { self.value = value }
}
