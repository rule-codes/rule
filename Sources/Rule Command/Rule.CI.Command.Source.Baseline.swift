import File_System
import GitHub
import JSON
import Process
import Rule
import Rule_GitHub
import Rule_Source
import Rule_Source_Policy
import Rule_Source_Workspace
import Source_Report
import Thread

extension Rule.CI.Command.Source {
    /// The commit a measured commit is compared with, and its counts.
    enum Baseline {}
}

extension Rule.CI.Command.Source.Baseline {
    /// The commit `revision` of `repository` is compared with: its first
    /// parent. `nil` when `revision` has no parent: there is nothing to
    /// compare with.
    static func revision(
        for revision: Swift.String,
        of repository: GitHub::GitHub.Repository.Slug
    ) throws(Rule.Error) -> Swift.String? {
        do throws(Rule.GitHub.Release.Error) {
            let baseline = try Rule.GitHub.History.parent(of: revision, repository: repository)
            return baseline == revision ? nil : baseline
        } catch {
            throw .configuration("cannot tell the ratchet's baseline commit of \(repository): \(error)")
        }
    }

    /// The swift-linter counts of `repository` at `baseline`: the ones kept
    /// in `tools` for `measurer` when the commit was measured before, else
    /// measured in a checkout of its own by the linter `linter` with the
    /// tools in `tools`, and then kept. `nil` when that commit cannot be
    /// measured: there is no comparison.
    static func counts(
        of repository: GitHub::GitHub.Repository.Slug,
        at baseline: Swift.String,
        bundle: Rule.Source.Bundle,
        measurer: Swift.String,
        xcodeApplication: Swift.String?,
        tools: File.Directory?,
        linter: Rule.Source.Application.Executable,
        standing: Rule.Repository.Standing?
    ) async throws(Rule.Error) -> [Swift.String: Swift.Int]? {
        if let kept = Rule.CI.Command.Source.Record.counts(
            of: repository,
            at: baseline,
            measurer: measurer,
            in: tools
        ) {
            return kept
        }
        guard
            let measured = try await Self.measure(
                repository,
                at: baseline,
                bundle: bundle,
                xcodeApplication: xcodeApplication,
                tools: tools,
                linter: linter,
                standing: standing
            )
        else { return nil }
        Rule.CI.Command.Source.Record.keep(measured, of: repository, at: baseline, measurer: measurer, in: tools)
        return measured
    }

    private static func measure(
        _ repository: GitHub::GitHub.Repository.Slug,
        at baseline: Swift.String,
        bundle: Rule.Source.Bundle,
        xcodeApplication: Swift.String?,
        tools: File.Directory?,
        linter: Rule.Source.Application.Executable,
        standing: Rule.Repository.Standing?
    ) async throws(Rule.Error) -> [Swift.String: Swift.Int]? {
        let anchor: File.Path
        do throws(File.Path.Error) {
            anchor = try File.Path.Temporary.deterministic(prefix: "rule-source-baseline", key: "", suffix: "")
        } catch {
            throw .filesystem("cannot resolve a temporary directory: \(error)")
        }
        let directory: File.Directory
        do throws(File.Path.Temporary.Error) {
            directory = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-source-baseline-"))
        } catch {
            throw .filesystem("cannot mint a directory for the baseline checkout: \(error)")
        }
        defer {
            do throws(File.System.Delete.Error) {
                if directory.stat.exists { try directory.delete.recursive() }
            } catch {}
        }
        let root = "\(directory.path)"
        do throws(Either<Kernel.Thread.Pool.Error, Rule.Error>) {
            try await Thread::Thread.Pool.shared.run { () throws(Rule.Error) in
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
        let report: Rule::Rule.Source.Report
        do throws(Rule.Error) {
            let subject = try Rule.Source.Workspace.subject(repository: repository, revision: baseline, root: root)
            let application = Rule.Source.Application(standing: standing)
            let preparation = try await application.prepare(
                subject: subject,
                xcodeApplication: xcodeApplication,
                tools: tools,
                linter: linter
            )
            let measured = try await application.measure(subject: subject, bundle: bundle, preparation: preparation)
            do throws(JSON.Error) {
                report = try .init(jsonString: measured.json.serialize(keys: true ? .sorted : .preserved))
            } catch {
                throw .configuration("baseline report serialization did not parse: \(error)")
            }
        } catch {
            return nil
        }
        if case .unmeasured = Rule::Rule.Source.Report.Status(report, expected: report.commitment) { return nil }
        return Rule.CI.Command.Source.Ratchet.counts(report)
    }

    /// Checks out `baseline` of `repository` alone into the empty directory
    /// `root`. It blocks, so it runs on a thread of its own.
    private static func checkout(
        _ baseline: Swift.String,
        of repository: GitHub::GitHub.Repository.Slug,
        at root: Swift.String
    ) throws(Rule.Error) {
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
        repository: GitHub::GitHub.Repository.Slug,
        revision: Swift.String,
        counts: [Swift.String: Swift.Int],
        bundle: Rule.Source.Bundle,
        measurer: Swift.String,
        xcodeApplication: Swift.String?,
        tools: File.Directory?,
        linter: Rule.Source.Application.Executable,
        standing: Rule.Repository.Standing?
    ) async throws(Rule.Error) -> (failing: [Swift.String], notes: [Swift.String]) {
        guard let baseline = try Self.revision(for: revision, of: repository) else {
            return ([], ["ratchet: \(repository) has no earlier commit to compare with"])
        }
        guard
            let before = try await Self.counts(
                of: repository,
                at: baseline,
                bundle: bundle,
                measurer: measurer,
                xcodeApplication: xcodeApplication,
                tools: tools,
                linter: linter,
                standing: standing
            )
        else {
            return ([], ["ratchet: baseline \(baseline.prefix(7)) of \(repository) could not be measured; nothing was compared"])
        }
        let failing = Rule.CI.Command.Source.Ratchet.overruns(
            repository: "\(repository)",
            counts: counts,
            baseline: before,
            at: baseline
        )
        return (failing, failing.isEmpty ? ["ratchet: no rule has more findings than at \(baseline.prefix(7))"] : [])
    }
}
