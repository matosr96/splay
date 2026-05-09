import Foundation
import Observation

@MainActor
@Observable
final class JobsManager {
    var jobs: [ArchiveJob] = []
    private var batchHasFired = true

    func enqueue(_ urls: [URL]) {
        var enqueuedAny = false
        for url in urls {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir),
                  !isDir.boolValue else { continue }

            let job = ArchiveJob(sourceURL: url)
            jobs.append(job)
            enqueuedAny = true
            Task { await run(job) }
        }
        if enqueuedAny {
            batchHasFired = false
            updateDock()
        }
    }

    func clearFinished() {
        jobs.removeAll { $0.status.isTerminal }
        updateDock()
    }

    func remove(_ job: ArchiveJob) {
        jobs.removeAll { $0.id == job.id }
        updateDock()
    }

    var hasActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    var activeCount: Int {
        jobs.filter { !$0.status.isTerminal }.count
    }

    private func run(_ job: ArchiveJob) async {
        job.status = .extracting
        job.startedAt = Date()
        updateDock()

        let url = job.sourceURL
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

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

        finalizeIfBatchDone()
    }

    private func updateDock() {
        DockProgress.update(activeCount: activeCount)
    }

    private func finalizeIfBatchDone() {
        updateDock()
        guard activeCount == 0, !batchHasFired else { return }
        batchHasFired = true

        let extracted = jobs.reduce(into: 0) { sum, j in
            if case .done = j.status { sum += 1 }
        }
        let failed = jobs.reduce(into: 0) { sum, j in
            if case .failed = j.status { sum += 1 }
        }
        guard extracted + failed > 0 else { return }

        let sample = jobs.last(where: {
            if case .done = $0.status { return true }; return false
        })?.displayName

        Notifications.shared.notifyBatchDone(
            extracted: extracted,
            failed: failed,
            sampleName: sample
        )
    }
}
