import Foundation
import Observation

@MainActor
@Observable
final class JobsManager {
    static let shared = JobsManager()

    var jobs: [ArchiveJob] = []
    private var batchHasFired = true

    init() {}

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

    /// Submit a password to retry an extraction that requires authentication.
    func submitPassword(_ password: String, for job: ArchiveJob) {
        guard case .passwordRequired = job.status else { return }
        guard !password.isEmpty else { return }

        job.lastPasswordAttempt = password
        job.passwordError = nil
        job.status = .extracting
        updateDock()

        Task { await run(job, password: password) }
    }

    var hasActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    var activeCount: Int {
        jobs.filter { !$0.status.isTerminal && !$0.status.isWaitingForUser }.count
    }

    // MARK: - Private

    private func run(_ job: ArchiveJob, password: String? = nil) async {
        if password == nil {
            job.status = .extracting
            job.startedAt = Date()
        }
        updateDock()

        let url = job.sourceURL
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

        // Inspect archive: count files, detect encryption (only on first attempt).
        if password == nil {
            let inspection = await Extractor.inspect(archive: url)
            if let total = inspection.count {
                job.totalFiles = total
            }
            if inspection.encrypted {
                job.status = .passwordRequired
                updateDock()
                return
            }
        } else {
            // Reset progress for retry attempts.
            job.filesProcessed = 0
            job.progress = 0
        }

        do {
            for try await event in Extractor.extract(archive: url, password: password) {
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
                    job.lastPasswordAttempt = nil
                    job.passwordError = nil
                }
            }
        } catch let failure as Extractor.Failure {
            switch failure.kind {
            case .needsPassword:
                job.status = .passwordRequired
            case .wrongPassword:
                job.passwordError = "Wrong password — try again"
                job.status = .passwordRequired
            case .generic:
                job.status = .failed(failure.message)
                job.finishedAt = Date()
            }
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
        let stillWorking = jobs.contains { !$0.status.isTerminal }
        guard !stillWorking, !batchHasFired else { return }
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
