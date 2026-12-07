import Byte
import FIPS_180_4
import File_System
public import Rule_Model
public import Rule_Source_Policy
internal import Rule_Source_Profile
import Rule_Source_Workspace
import Source_Execution
import Source_Linter
public import Source_Measurement
internal import Source_Profile
import Source_Repair
import Thread

extension Rule.Source.Application {
    /// The SwiftLint rules whose own correction is not applied.
    ///
    /// `syntactic_sugar` writes `Array<T>` as `[T]`, which names the standard library's array; in a package that
    /// has a type of its own named `Array`, the corrected code names another type and may not build.
    static let uncorrected: Swift.Set<Swift.String> = ["syntactic_sugar"]

    /// Takes `paths`, relative to `root`, out of the Git index of the checkout there.
    ///
    /// Git lists a file a repair moved or removed until its path leaves the index, and a lint reads the files Git
    /// lists. The working tree is not touched, and a path the index does not hold is passed over.
    public func unlist(
        // swift-linter:disable:next raw concept
        // REASON: paths inside the repository as Git lists them, handed to Git as they are; looked at Path and File.Path, which add a parse that can fail.
        _ paths: [Swift.String],
        root: Swift.String,
        git: Swift.String
    ) async throws(Rule.Error) {
        guard !paths.isEmpty else { return }
        let result = await process.run(
            git,
            ["rm", "--cached", "--quiet", "--ignore-unmatch", "--"] + paths,
            root,
            [:]
        )
        guard result.status == 0 else {
            throw .process("git could not take the repaired paths out of its index: \(result.diagnostics)")
        }
    }

    /// Applies the repairs the linter's rules propose for `subject`, and then
    /// SwiftLint's own corrections.
    ///
    /// The package's files, `paths` relative to its root, are copied to a
    /// directory of the package's name under the temporary directory and
    /// repaired there. The copy is not under `.source`: rules pass over a
    /// file whose path has a hidden directory, and the copy must lint as the
    /// package does. The linter is run on the copy;
    /// each file and rule that has a finding and a proposed edit gets that
    /// edit, one edit for a file in a round, and the linter is run again. An
    /// edit stays only when the rule then has fewer findings in the files the
    /// edit touched, and no other rule has more there, so that a repair does
    /// not trade its finding for another rule's; any other edit is taken
    /// back and named in the result.
    /// A file where a finding of the rule is suppressed keeps that rule's
    /// findings: a person excused them. The rounds end when nothing is
    /// proposed, when a state repeats, or after `rounds`. SwiftLint then
    /// corrects the copy with `--fix`, for the rules of the policy but
    /// those in `uncorrected`.
    ///
    /// What differs between the copy and the package is applied to the
    /// package as one `Source.Repair.Transaction`, which changes every file
    /// or none. Only `.swift` files are rewritten, made, moved or removed.
    public func mend(
        subject: Source_Measurement::Source.Subject,
        bundle: Rule.Source.Bundle,
        // swift-linter:disable:next raw concept
        // REASON: paths inside the repository as Git lists them, with / on every platform, compared whole with a subject's artifact paths; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        paths: [Swift.String],
        preparation: Rule.Source.Preparation,
        rounds: Swift.Int = 24
    ) async throws(Rule.Error) -> Rule.Source.Repaired {
        guard preparation.binding == .package(subject.binding) else {
            throw .configuration("source preparation is for another subject than \(subject.identity)")
        }
        if let reason = Self.staleness(of: preparation) {
            throw .configuration("source preparation is stale: \(reason.code): \(reason.detail)")
        }
        let policy = Rule.Source.Policy.current
        let linter = Source_Measurement::Source.Engine.ID("swift-linter")
        let swiftLint = Source_Measurement::Source.Engine.ID("swiftlint")
        let profile = policy.profile(
            swiftFormat: (
                executable: preparation.swiftFormatExecutable, tool: preparation.swiftFormatTool,
                configurationPath: preparation.location(of: policy.swiftFormat.path)
            ),
            swiftLint: (
                executable: preparation.swiftLintExecutable, tool: preparation.swiftLintTool,
                configurationPath: preparation.location(of: policy.swiftLint.path)
            ),
            linter: (
                executable: preparation.linterExecutable, tool: preparation.linterTool,
                configurationPath: preparation.location(of: "\(bundle.token)-source-linter-profile.json")
            ),
            bundle: bundle,
            linterRules: Rule.Source.Profile(policy: policy).rules(for: bundle),
            repository: subject.repository.flatMap { Rule.Repository.Coordinate($0) },
            linterEnvironment: Self.runtime(swiftFormat: preparation.swiftFormatExecutable)
        )
        let execution: Source_Execution::Source.Execution
        do throws(Source_Execution::Source.Execution.Error) {
            execution = try .init(drivers: [.linter(process: process, generated: { Self.generated(in: $0) })])
        } catch {
            throw .configuration("cannot register the swift-linter engine: \(error)")
        }

        let files = Self.files(root: subject.root)
        let anchor: File.Path
        do throws(File.Path.Error) {
            anchor = try File.Path.Temporary.deterministic(prefix: "rule-source-repair", key: "", suffix: "")
        } catch {
            throw .filesystem("cannot resolve a temporary directory: \(error)")
        }
        let holder: File.Directory
        do throws(File.Path.Temporary.Error) {
            holder = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-source-repair-"))
        } catch {
            throw .filesystem("cannot mint a directory for the copy to repair: \(error)")
        }
        defer {
            do throws(File.System.Delete.Error) {
                if holder.stat.exists { try holder.delete.recursive() }
            } catch {}
        }
        let named = subject.root.split(separator: "/").last.map(Swift.String.init) ?? "package"
        let scratch: File.Directory
        do throws(File.Path.Error) {
            scratch = File.Directory(
                try File.Path(holder.description + "/" + (named.hasPrefix(".") ? "package" : named))
            )
        } catch {
            throw .filesystem("cannot name the directory for the copy to repair: \(error)")
        }
        let staged = Self.files(root: scratch.description)
        let prefix = scratch.description.hasSuffix("/") ? scratch.description : scratch.description + "/"
        let root = subject.root.hasSuffix("/") ? subject.root : subject.root + "/"
        let kept =
            preparation.directory.description.hasPrefix(root)
            ? Swift.String(preparation.directory.description.dropFirst(root.count)) + "/" : nil

        var originals: [Swift.String: [Swift.UInt8]] = [:]
        for path in paths {
            if let kept, path.hasPrefix(kept) { continue }
            guard case .success(let contents) = files.read(path) else { continue }
            originals[path] = contents
            if case .failure(let reason) = staged.write(path, contents) {
                throw .filesystem("cannot stage \(path): \(reason.detail)")
            }
        }
        for path in subject.paths(of: .swift) where originals[path] == nil {
            throw .filesystem("cannot read \(path)")
        }

        var state = originals
        var pending: [Edit] = []
        var refused: Swift.Set<Swift.String> = []
        var declined: [Swift.String: Swift.String] = [:]
        var seen: Swift.Set<Swift.String> = []
        var round = 0
        var governed: [Swift.String] = []
        while true {
            let copy = try Rule.Source.Workspace.subject(
                identity: subject.identity,
                root: scratch.description,
                paths: state.keys.sorted()
            )
            governed = copy.governed.paths(of: .swift)
            let measurements = await execution.measure(copy, profile: profile, engines: [linter])
            guard let measurement = measurements.first(where: { $0.engine == linter }) else {
                throw .process("swift-linter returned no measurement of the staged repair")
            }
            let findings: [Source_Measurement::Source.Finding]
            switch measurement.verdict {
            case .clean, .notRequested: findings = []
            case .findings(let found): findings = found

            case .unmeasured(let reasons):
                throw .process("swift-linter did not measure the staged repair: \(Self.reasons(reasons))")
            }
            var counts: [Swift.String: Swift.Int] = [:]
            var rules: [Swift.String: [Swift.String: Swift.Int]] = [:]
            for finding in findings {
                guard let file = finding.diagnostic.location.file.path, file.hasPrefix(prefix) else { continue }
                let path = Swift.String(file.dropFirst(prefix.count))
                counts[Self.key(finding.rule, path), default: 0] += 1
                rules[path, default: [:]][finding.rule.token, default: 0] += 1
            }
            var excused: Swift.Set<Swift.String> = []
            for finding in measurement.suppressions {
                guard let file = finding.diagnostic.location.file.path, file.hasPrefix(prefix) else { continue }
                excused.insert(Self.key(finding.rule, Swift.String(file.dropFirst(prefix.count))))
            }

            var reverted = false
            for edit in pending {
                let after = edit.changes.keys.reduce(0) { $0 + (counts[Self.key(edit.rule, $1)] ?? 0) }
                var others: [Swift.String: Swift.Int] = [:]
                for path in edit.changes.keys {
                    for (rule, count) in rules[path] ?? [:] { others[rule, default: 0] += count }
                }
                let traded = others.contains { $0.value > (edit.others[$0.key] ?? 0) }
                guard after >= edit.before || traded else { continue }
                for (path, contents) in edit.snapshot {
                    try Self.stage(contents, at: path, in: staged)
                    state[path] = contents
                }
                refused.insert(edit.identity)
                declined[edit.file] =
                    after >= edit.before
                    ? "the repair of '\(edit.rule.token)' cleared no finding and was taken back"
                    : "the repair of '\(edit.rule.token)' made a finding of another rule and was taken back"
                reverted = true
            }
            pending = []
            if reverted { continue }
            guard round < rounds, seen.insert(Self.digest(of: state)).inserted else { break }
            round += 1

            var touched: Swift.Set<Swift.String> = []
            let proposals = measurement.repairs.sorted { ($0.file, $0.rule.token) < ($1.file, $1.rule.token) }
            for evidence in proposals {
                guard case .edits(let edits) = evidence.disposition, evidence.file.hasPrefix(prefix) else {
                    continue
                }
                let file = Swift.String(evidence.file.dropFirst(prefix.count))
                let key = Self.key(evidence.rule, file)
                guard let before = counts[key], before > 0, let contents = state[file] else { continue }
                guard !excused.contains(key) else {
                    declined[file] = "a finding of '\(evidence.rule.token)' is suppressed there, so its repair is a person's"
                    continue
                }
                let identity = key + "\u{0}" + Self.digest(contents)
                guard !refused.contains(identity) else { continue }
                let changes: [Swift.String: [Swift.UInt8]?]
                switch Self.changes(of: edits, prefix: prefix, in: state) {
                case .failure(let reason):
                    refused.insert(identity)
                    declined[file] = "the repair of '\(evidence.rule.token)' cannot be applied: \(reason)"
                    continue

                case .success(let staged): changes = staged
                }
                guard touched.isDisjoint(with: changes.keys) else { continue }
                touched.formUnion(changes.keys)
                var snapshot: [Swift.String: [Swift.UInt8]?] = [:]
                for (path, contents) in changes {
                    snapshot[path] = .some(state[path])
                    try Self.stage(contents, at: path, in: staged)
                    state[path] = contents
                }
                pending.append(
                    .init(
                        rule: evidence.rule,
                        file: file,
                        identity: identity,
                        before: changes.keys.reduce(0) { $0 + (counts[Self.key(evidence.rule, $1)] ?? 0) },
                        others: changes.keys.reduce(into: [:]) { sum, path in
                            for (rule, count) in rules[path] ?? [:] { sum[rule, default: 0] += count }
                        },
                        changes: changes,
                        snapshot: snapshot
                    )
                )
            }
            if pending.isEmpty { break }
        }

        if let engine = profile.engines.first(where: { $0.id == swiftLint }), !governed.isEmpty {
            let corrected = await process.run(
                engine.executable,
                [
                    "lint", "--fix", "--quiet", "--no-cache", "--silence-deprecation-warnings",
                    "--config", engine.configurationPath,
                ]
                    + engine.rules.filter { !Self.uncorrected.contains($0.token) }
                    .flatMap { ["--only-rule", $0.token] }
                    + governed.map { prefix + $0 },
                scratch.description,
                engine.environment
            )
            if corrected.status == 0 {
                for path in governed {
                    guard case .success(let contents) = staged.read(path), state[path] != contents else {
                        continue
                    }
                    state[path] = contents
                }
            } else {
                declined["swiftlint --fix"] =
                    "SwiftLint corrected nothing: status \(corrected.status): \(corrected.diagnostics)"
            }
            // SwiftLint corrects no superfluous_disable_command; a lint with every rule of the policy finds them,
            // and the directive loses the rule it names.
            let linted = await process.run(
                engine.executable,
                [
                    "lint", "--quiet", "--no-cache", "--silence-deprecation-warnings", "--reporter", "json",
                    "--config", engine.configurationPath,
                ]
                    + engine.rules.flatMap { ["--only-rule", $0.token] }
                    + governed.map { prefix + $0 },
                scratch.description,
                engine.environment
            )
            for (path, disables) in Self.superfluousDisables(in: linted.output, prefix: prefix) {
                guard let contents = state[path] else { continue }
                let text = Swift.String(decoding: contents, as: Swift.UTF8.self)
                let mended = Swift.Array(Self.withoutSuperfluousDisables(text, disables).utf8)
                guard mended != contents else { continue }
                try Self.stage(mended, at: path, in: staged)
                state[path] = mended
            }
        }

        var operations: [Source_Repair::Source.Repair.Operation] = []
        var postconditions: [Source_Repair::Source.Repair.Postcondition] = []
        var rewritten: [Swift.String] = []
        var deleted: [Swift.String] = []
        var moved: [Rule.Source.Repaired.Moved] = []
        var created = state.keys.filter { originals[$0] == nil }.sorted()
        for path in originals.keys.sorted() {
            guard let original = originals[path] else { continue }
            guard let contents = state[path] else {
                postconditions.append(.absent(path: path))
                if let index = created.firstIndex(where: { state[$0] == original }) {
                    let destination = created.remove(at: index)
                    operations.append(.move(from: path, to: destination, expected: Self.digest(original)))
                    postconditions.append(.file(path: destination, digest: Self.digest(original)))
                    moved.append(.init(from: path, to: destination))
                } else {
                    operations.append(.delete(path: path, expected: Self.digest(original)))
                    deleted.append(path)
                }
                continue
            }
            guard contents != original else { continue }
            operations.append(.rewrite(path: path, expected: Self.digest(original), replacement: contents))
            postconditions.append(.file(path: path, digest: Self.digest(contents)))
            rewritten.append(path)
        }
        for path in created {
            guard let contents = state[path] else { continue }
            operations.append(.create(path: path, contents: contents))
            postconditions.append(.file(path: path, digest: Self.digest(contents)))
        }
        let refusals = declined.map { Rule.Source.Repaired.Declined(file: $0.key, reason: $0.value) }
        guard !operations.isEmpty else { return .init(rewritten: [], declined: refusals) }

        let sources = Source_Repair::Source.SourceSet.digest(
            subject.paths(of: .swift).map { .init(path: $0, contents: originals[$0] ?? []) }
        )
        let applied = Source_Repair::Source.Repair.Transaction().apply([
            .init(
                plan: .init(
                    subject: subject.binding,
                    profile: profile.digest,
                    sources: sources,
                    operations: operations,
                    refusals: [],
                    postconditions: postconditions
                ),
                subject: subject.binding,
                profile: profile.digest,
                sources: sources,
                files: files
            )
        ])
        if case .failure(let reason) = applied {
            throw .filesystem("source repair was not applied: \(reason.code): \(reason.detail)")
        }
        return .init(rewritten: rewritten, created: created, deleted: deleted, moved: moved, declined: refusals)
    }
}

extension Rule.Source.Application {
    /// One proposal applied to the staged copy, until the next measurement
    /// says whether it stays.
    private struct Edit {
        let rule: Source_Measurement::Source.Rule.ID
        let file: Swift.String
        let identity: Swift.String
        let before: Swift.Int
        let others: [Swift.String: Swift.Int]
        let changes: [Swift.String: [Swift.UInt8]?]
        let snapshot: [Swift.String: [Swift.UInt8]?]
    }

    private static func key(_ rule: Source_Measurement::Source.Rule.ID, _ file: Swift.String) -> Swift.String {
        rule.token + "\u{0}" + file
    }

    private static func reasons(_ reasons: [Source_Measurement::Source.Reason]) -> Swift.String {
        reasons.map { "\($0.code): \($0.detail)" }.joined(separator: "; ")
    }

    private static func digest(_ contents: [Swift.UInt8]) -> Swift.String {
        NIST.FIPS.`180`.`4`.SHA256.digest(contents.map(Byte.init(_:))).hex
    }

    private static func digest(of state: [Swift.String: [Swift.UInt8]]) -> Swift.String {
        var text = ""
        for path in state.keys.sorted() {
            text += path + "\u{0}" + digest(state[path] ?? []) + "\n"
        }
        return digest(Swift.Array(text.utf8))
    }

    /// Writes `contents` at `path` of the staged copy, or removes the file
    /// there when it is `nil`.
    private static func stage(
        _ contents: [Swift.UInt8]?,
        at path: Swift.String,
        in staged: Source_Repair::Source.Repair.FileSystem
    ) throws(Rule.Error) {
        let result: Result<Void, Source_Measurement::Source.Reason> =
            if let contents {
                staged.write(path, contents)
            } else if staged.exists(path) {
                staged.delete(path)
            } else {
                .success(())
            }
        if case .failure(let reason) = result {
            throw .filesystem("cannot stage \(path): \(reason.detail)")
        }
    }

    /// What `edits` do to `state`, by path: the new text, or `nil` for a file
    /// that goes. An edit that names a file outside the package or one that
    /// is not Swift source, rewrites or moves a file that is not there, or
    /// lands on a file that is, has no changes and a reason.
    static func changes(
        of edits: [Source_Measurement::Source.Repair.Evidence.Edit],
        prefix: Swift.String,
        in state: [Swift.String: [Swift.UInt8]]
    ) -> Result<[Swift.String: [Swift.UInt8]?], Rule.Source.Repaired.Refusal> {
        var changes: [Swift.String: [Swift.UInt8]?] = [:]
        func current(_ path: Swift.String) -> [Swift.UInt8]? {
            if let change = changes[path] { return change }
            return state[path]
        }
        func relative(_ path: Swift.String) -> Swift.String? {
            let relative = path.hasPrefix(prefix) ? Swift.String(path.dropFirst(prefix.count)) : path
            guard !relative.isEmpty, !relative.hasPrefix("/"), relative.hasSuffix(".swift"),
                !relative.split(separator: "/", omittingEmptySubsequences: false).contains(where: {
                    $0.isEmpty || $0 == "." || $0 == ".."
                })
            else { return nil }
            return relative
        }
        /// Whether a file can land at `path`: no file is there, also when letter case is ignored, and no other
        /// file of the same target has its name, which one module cannot hold twice. Files an earlier repair of
        /// the round moved or made count (rule-codes/coder had two files moved to one name in one round).
        func free(_ path: Swift.String) -> Swift.Bool {
            guard current(path) == nil else { return false }
            let folded = path.lowercased().split(separator: "/")
            func clashes(_ other: Swift.String) -> Swift.Bool {
                let components = other.lowercased().split(separator: "/")
                guard components != folded else { return true }
                return folded.count > 2 && components.count > 2 && components.last == folded.last
                    && components.prefix(2).elementsEqual(folded.prefix(2))
            }
            return !state.keys.contains { current($0) != nil && clashes($0) }
                && !changes.contains { $0.value != nil && clashes($0.key) }
        }
        for edit in edits {
            switch edit {
            case .rewrite(let path, let contents):
                guard let path = relative(path) else { return .failure(.init("\(path) is no source file of the package")) }
                guard current(path) != nil else { return .failure(.init("\(path) is not there to rewrite")) }
                changes[path] = .some(Swift.Array(contents.utf8))

            case .create(let path, let contents):
                guard let path = relative(path) else { return .failure(.init("\(path) is no source file of the package")) }
                guard free(path) else { return .failure(.init("\(path) is there already")) }
                changes[path] = .some(Swift.Array(contents.utf8))

            case .move(let from, let to):
                guard let from = relative(from), let to = relative(to) else {
                    return .failure(.init("\(from) or \(to) is no source file of the package"))
                }
                guard let contents = current(from) else { return .failure(.init("\(from) is not there to move")) }
                changes[from] = .some(nil)
                guard free(to) else { return .failure(.init("\(to) is there already")) }
                changes[to] = .some(contents)

            case .delete(let path):
                guard let path = relative(path) else { return .failure(.init("\(path) is no source file of the package")) }
                guard current(path) != nil else { return .failure(.init("\(path) is not there to remove")) }
                changes[path] = .some(nil)
            }
        }
        return .success(changes)
    }
}
