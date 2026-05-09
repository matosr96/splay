import Foundation
import Observation

@MainActor
@Observable
final class JobsManager {
    var jobs: [ArchiveJob] = []

    func enqueue(_ urls: [URL]) {
        for url in urls {
            // Filter directories — only files
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir),
                  !isDir.boolValue else { continue }

            let job = ArchiveJob(sourceURL: url)
            jobs.append(job)
            Task { await run(job) }
        }
    }

    func clearFinished() {
        jobs.removeAll { $0.status.isTerminal }
    }

    func remove(_ job: ArchiveJob) {
        jobs.removeAll { $0.id == job.id }
    }

    var hasActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    private func run(_ job: ArchiveJob) async {
        job.status = .extracting
        job.startedAt = Date()

        let url = job.sourceURL
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

        // Best-effort pre-count for determinate progress
        if let total = await Extractor.countFiles(in: url) {
            job.totalFiles = total
        }

        do {
            for try await event in Extractor.extract(archive: url) {
                switch event {
                case .fileExtracted:
                    job.filesProcessed += 1
                    if let total = job.totalFiles, total > 0 {
                        job.progress = min(1.0, Double(job.filesProcessed) / Double(total))
                    }
                case .completed(let outputURL):
                    job.extractedURL = outputURL
                    job.progress = 1.0
                    job.status = .done
                    job.finishedAt = Date()
                }
            }
        } catch let failure as Extractor.Failure {
            job.status = .failed(failure.message)
            job.finishedAt = Date()
        } catch {
            job.status = .failed(error.localizedDescription)
            job.finishedAt = Date()
        }
    }
}
