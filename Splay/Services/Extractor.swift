import Foundation

enum Extractor {
    enum Event {
        case fileExtracted
        case completed(outputDirectory: URL)
    }

    struct Failure: Error {
        let message: String
        let kind: Kind

        enum Kind {
            case generic
            case wrongPassword
            case needsPassword
        }
    }

    /// Inspects the archive via `lsar -j`. Returns total entry count and whether the archive is encrypted.
    static func inspect(archive: URL) async -> (count: Int?, encrypted: Bool) {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = BinaryLocator.lsar
            process.arguments = ["-j", archive.path]

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()

            process.terminationHandler = { _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    continuation.resume(returning: (nil, false))
                    return
                }

                let entries = json["lsarContents"] as? [[String: Any]] ?? []
                let encrypted = entries.contains { entry in
                    (entry["XADIsEncrypted"] as? Int ?? 0) == 1
                        || (entry["XADIsEncrypted"] as? Bool ?? false)
                } || (json["lsarEncryption"] as? Int ?? 0) == 1

                continuation.resume(returning: (entries.isEmpty ? nil : entries.count, encrypted))
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: (nil, false))
            }
        }
    }

    /// Runs `unar` and yields events as files are extracted. Output goes to the archive's parent folder.
    /// Pass a non-nil password for encrypted archives.
    static func extract(archive: URL, password: String? = nil) -> AsyncThrowingStream<Event, Error> {
        AsyncThrowingStream { continuation in
            let process = Process()
            process.executableURL = BinaryLocator.unar

            let outputDir = archive.deletingLastPathComponent()
            var arguments: [String] = ["-o", outputDir.path, "-f"]
            if let password, !password.isEmpty {
                arguments.append(contentsOf: ["-p", password])
            }
            arguments.append(archive.path)
            process.arguments = arguments

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            let stderrBox = MutableBox(Data())
            stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                if !chunk.isEmpty {
                    stderrBox.value.append(chunk)
                }
            }

            let stdoutBuffer = MutableBox(Data())
            let resultPathBox = MutableBox<String?>(nil)
            let stdoutTextBox = MutableBox("")
            stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty else { return }
                stdoutBuffer.value.append(chunk)

                while let nl = stdoutBuffer.value.firstIndex(of: 0x0A) {
                    let lineData = stdoutBuffer.value.subdata(in: stdoutBuffer.value.startIndex..<nl)
                    stdoutBuffer.value.removeSubrange(stdoutBuffer.value.startIndex...nl)
                    guard let line = String(data: lineData, encoding: .utf8) else { continue }
                    stdoutTextBox.value += line + "\n"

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
                        resolved = path.hasPrefix("/")
                            ? URL(fileURLWithPath: path)
                            : outputDir.appendingPathComponent(path)
                    } else {
                        resolved = outputDir
                    }
                    continuation.yield(.completed(outputDirectory: resolved))
                    continuation.finish()
                } else {
                    let stderr = String(data: stderrBox.value, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let combined = stderr + "\n" + stdoutTextBox.value
                    let kind = classifyFailure(combined: combined, hadPassword: password != nil)
                    let lastLine = stderr.split(separator: "\n").last.map(String.init) ?? stderr
                    let message = lastLine.isEmpty
                        ? "Extraction failed (exit code \(proc.terminationStatus))"
                        : lastLine
                    continuation.finish(throwing: Failure(message: message, kind: kind))
                }
            }

            do {
                try process.run()
            } catch {
                continuation.finish(throwing: Failure(message: error.localizedDescription, kind: .generic))
            }
        }
    }

    private static func parseSuccessLine(_ line: String) -> String? {
        let prefix = "Successfully extracted to \""
        guard line.hasPrefix(prefix) else { return nil }
        let rest = line.dropFirst(prefix.count)
        guard let endIndex = rest.range(of: "\".", options: .backwards)?.lowerBound else { return nil }
        return String(rest[rest.startIndex..<endIndex])
    }

    private static func classifyFailure(combined: String, hadPassword: Bool) -> Failure.Kind {
        let lower = combined.lowercased()
        let mentionsPassword = lower.contains("password") || lower.contains("encrypted") || lower.contains("wrong key")
        if mentionsPassword {
            return hadPassword ? .wrongPassword : .needsPassword
        }
        return .generic
    }
}

private final class MutableBox<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) { self.value = value }
}
