import File_System
import GitHub_Standard
import Institute_CI_Model
import Institute_GitHub
import Institute_Model
import Institute_Source
import Institute_Source_Policy
import Institute_Source_Workspace
import JSON
import Process
import Source_Report
import Thread_Pool

extension Institute.CI.Command.Source {
    /// The commit a measured commit is compared with, and its counts.
    enum Baseline {}
}

extension Institute.CI.Command.Source.Baseline {
    /// The lint job, as every workflow run names it.
    static let job = "Quality · source"

    /// The commit `revision` of `repository` is compared with: the newest
    /// commit of `main` whose lint job passed, and where no run has one,
    /// the first parent of `revision`. `nil` when that is `revision` itself
    /// or `revision` has no parent: there is nothing to compare with.
    static func revision(
        for revision: Swift.String,
        of repository: GitHub_Standard::GitHub.Repository.Slug
    ) throws(Institute.Error) -> Swift.String? {
        do throws(Institute.GitHub.Release.Error) {
            var baseline = try Institute.GitHub.History.passed(job: job, repository: repository, branch: "main")
            if baseline == nil {
                baseline = try Institute.GitHub.History.parent(of: revision, repository: repository)
            }
            return baseline == revision ? nil : baseline
        } catch {
            throw .configuration("cannot tell the ratchet's baseline commit of \(repository): \(error)")
        }
    }

    /// The swift-linter counts of `repository` at `baseline`, measured in a
    /// checkout of its own by the linter `linter` with the tools in `tools`.
    /// `nil` when that commit cannot be measured: there is no comparison.
    static func counts(
        of repository: GitHub_Standard::GitHub.Repository.Slug,
        at baseline: Swift.String,
        bundle: Institute.Source.Bundle,
        xcodeApplication: Swift.String?,
        tools: File.Directory?,
        linter: Institute.Source.Application.Executable
    ) async throws(Institute.Error) -> [Swift.String: Swift.Int]? {
        let anchor: File.Path
        do throws(File.Path.Error) {
            anchor = try File.Path.Temporary.deterministic(prefix: "institute-source-baseline", key: "", suffix: "")
        } catch {
            throw .filesystem("cannot resolve a temporary directory: \(error)")
        }
        let directory: File.Directory
        do throws(File.Path.Temporary.Error) {
            directory = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "institute-source-baseline-"))
        } catch {
            throw .filesystem("cannot mint a directory for the baseline checkout: \(error)")
        }
        defer {
            do throws(File.System.Delete.Error) {
                if directory.stat.exists { try directory.delete.recursive() }
            } catch {}
        }
        let root = "\(directory.path)"
        do throws(Either<Kernel.Thread.Pool.Error, Institute.Error>) {
            try await Kernel.Thread.Pool.shared.run { () throws(Institute.Error) in
                try Self.checkout(baseline, of: repository, at: root)
            }
        } catch {
            switch error {
            case .left(let error):
                throw .filesystem("cannot check out baseline \(baseline) of \(repository): \(error)")
            case .right(let error):
                throw error
            }
        }
        let report: Source_Report::Source.Report
        do throws(Institute.Error) {
            let subject = try Institute.Source.Workspace.subject(repository: repository, revision: baseline, root: root)
            let application = Institute.Source.Application()
            let preparation = try await application.prepare(
                subject: subject,
                xcodeApplication: xcodeApplication,
                tools: tools,
                linter: linter
            )
            let measured = try await application.measure(subject: subject, bundle: bundle, preparation: preparation)
            do throws(JSON.Error) {
                report = try .init(jsonString: measured.jsonString(sortKeys: true))
            } catch {
                throw .configuration("baseline report serialization did not parse: \(error)")
            }
        } catch {
            return nil
        }
        if case .unmeasured = Source_Report::Source.Report.Status(report, expected: report.commitment) { return nil }
        return Institute.CI.Command.Source.Ratchet.counts(report)
    }

    /// Checks out `baseline` of `repository` alone into the empty directory
    /// `root`. It blocks, so it runs on a thread of its own.
    private static func checkout(
        _ baseline: Swift.String,
        of repository: GitHub_Standard::GitHub.Repository.Slug,
        at root: Swift.String
    ) throws(Institute.Error) {
        for arguments in [
            ["init", "--quiet", root],
            ["-C", root, "fetch", "--quiet", "--depth", "1", "https://github.com/\(repository).git", baseline],
            ["-C", root, "checkout", "--quiet", "--detach", baseline],
        ] {
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(executable: "/usr/bin/env", arguments: ["git"] + arguments, stdout: .pipe, stderr: .pipe)
                )
            } catch {
                throw .filesystem("cannot run git for the baseline checkout: \(error)")
            }
            guard case .exited(0) = output.status else {
                let message = Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                throw .filesystem("cannot check out baseline \(baseline) of \(repository): \(message)")
            }
        }
    }

    /// The overruns of `counts` at `revision` against the baseline commit:
    /// the ratchet's lines, or one line that says why nothing was compared.
    static func overruns(
        repository: GitHub_Standard::GitHub.Repository.Slug,
        revision: Swift.String,
        counts: [Swift.String: Swift.Int],
        bundle: Institute.Source.Bundle,
        xcodeApplication: Swift.String?,
        tools: File.Directory?,
        linter: Institute.Source.Application.Executable
    ) async throws(Institute.Error) -> (failing: [Swift.String], notes: [Swift.String]) {
        guard let baseline = try Self.revision(for: revision, of: repository) else {
            return ([], ["ratchet: \(repository) has no earlier commit to compare with"])
        }
        guard
            let before = try await Self.counts(
                of: repository,
                at: baseline,
                bundle: bundle,
                xcodeApplication: xcodeApplication,
                tools: tools,
                linter: linter
            )
        else {
            return ([], ["ratchet: baseline \(baseline.prefix(7)) of \(repository) could not be measured; nothing was compared"])
        }
        let failing = Institute.CI.Command.Source.Ratchet.overruns(
            repository: "\(repository)",
            counts: counts,
            baseline: before,
            at: baseline
        )
        return (failing, failing.isEmpty ? ["ratchet: no rule has more findings than at \(baseline.prefix(7))"] : [])
    }
}
