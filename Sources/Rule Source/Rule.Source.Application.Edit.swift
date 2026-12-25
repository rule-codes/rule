#if Command
    import Byte
    import File_System
    package import Git
    import NIST_FIPS_180_4
    package import Rule
    package import Rule_Source_Policy
    internal import Rule_Source_Profile
    import Rule_Source_Workspace
    import Source_Execution
    import Source_Linter
    package import Source_Measurement
    internal import Source_Profile
    import Source_Repair
    import SwiftParser
    import SwiftSyntax
    import Thread

    extension Rule.Source.Application {
        package func unlist(
            _ paths: [Git.Path],
            root: Swift.String,
            git: Swift.String
        ) async throws(Rule.Error) {
            guard !paths.isEmpty else { return }
            let result = await process.run(
                git,
                ["rm", "--cached", "--quiet", "--ignore-unmatch", "--"] + paths.map(\.description),
                root,
                [:]
            )
            guard result.status == 0 else {
                throw .process("git could not take the repaired paths out of its index: \(result.diagnostics)")
            }
        }

        package func mend(
            subject: Rule::Rule.Source.Subject,
            bundle: Rule.Source.Bundle,
            paths: [Git.Path],
            only: Swift.Set<Git.Path>? = nil,
            rules wanted: Swift.Set<Swift.String> = [],
            preparation: Rule.Source.Preparation,
            rounds: Swift.Int = 24
        ) async throws(Rule.Error) -> Rule.Source.Repaired {
            let unknown = wanted.subtracting(bundle.rules.map(\.token)).sorted()
            guard unknown.isEmpty else {
                throw .configuration("no rule of the \(bundle.token) bundle is named \(unknown.joined(separator: ", "))")
            }
            guard preparation.binding == .package(subject.binding) else {
                throw .configuration("source preparation is for another subject than \(subject.identity)")
            }
            if let reason = Self.staleness(of: preparation) {
                throw .configuration("source preparation is stale: \(reason.code): \(reason.detail)")
            }
            let changed = only
            let paths = paths.map(\.description)
            let only = only.map { Swift.Set($0.map(\.description)) }
            let policy = Rule.Source.Policy.current
            let linter = Rule::Rule.Source.Engine.ID("swift-linter")
            let swiftLint = Rule::Rule.Source.Engine.ID("swiftlint")
            let profile = policy.profile(
                format: (
                    executable: preparation.format.executable, tool: preparation.format.tool,
                    configuration: preparation.location(of: policy.format.document.path.description)
                ),
                lint: (
                    executable: preparation.lint.executable, tool: preparation.lint.tool.digest,
                    configuration: preparation.location(of: policy.lint.document.path.description)
                ),
                linter: (
                    executable: preparation.linter.executable, tool: preparation.linter.tool.digest,
                    configuration: preparation.location(of: "\(bundle.token)-source-linter-profile.json")
                ),
                bundle: bundle,
                linterRules: bundle.rules,
                repository: subject.repository.flatMap { Rule.Repository.Coordinate($0) },
                linterEnvironment: linterEnvironment(swiftFormat: preparation.format.executable)
            )
            let execution: Rule::Rule.Source.Execution
            do throws(Rule::Rule.Source.Execution.Error) {
                execution = try .init(drivers: [self.linter])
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
            for path in subject.paths(of: .swift) where originals[path.description] == nil {
                throw .filesystem("cannot read \(path)")
            }

            func selected(_ path: Git.Path) -> Swift.Bool {
                if upstream?.kept.contains(path.description) == true { return false }
                guard let only else { return true }
                return only.contains(path.description) || originals[path.description] == nil
            }

            var state = originals
            var pending: [Edit] = []
            var refused: Swift.Set<Swift.String> = []
            var declined: [Swift.String: Swift.String] = [:]
            var seen: Swift.Set<Swift.String> = []
            var round = 0
            var governed: [Swift.String] = []
            var repairs: [Rule.Source.Repaired.Repair] = []
            var narrow: Rule::Rule.Source.Execution?
            if let changed {
                do throws(Rule::Rule.Source.Execution.Error) {
                    narrow = try .init(drivers: [self.linter(only: changed)])
                } catch {
                    throw .configuration("cannot register the swift-linter engine: \(error)")
                }
            }
            while true {
                let copy = try Rule.Source.Workspace.subject(
                    identity: subject.identity,
                    root: scratch,
                    paths: state.keys.sorted()
                )
                governed = copy.governed.paths(of: .swift).map(\.description)
                let measurements = await (narrow ?? execution).measure(copy, profile: profile, engines: [linter])
                guard let measurement = measurements.first(where: { $0.engine == linter }) else {
                    throw .process("swift-linter returned no measurement of the staged repair")
                }
                let findings: [Rule::Rule.Source.Finding]
                switch passing([measurement], root: prefix).first?.verdict ?? measurement.verdict {
                case .clean, .notRequested: findings = []
                case .findings(let found): findings = found

                case .unmeasured(let reasons):
                    throw .process("swift-linter did not measure the staged repair: \(Self.reasons(reasons))")
                }
                var counts: [Swift.String: Swift.Int] = [:]
                var rules: [Swift.String: [Swift.String: Swift.Int]] = [:]
                for finding in findings {
                    guard let file = finding.diagnostic.location.file.path?.string, file.hasPrefix(prefix) else { continue }
                    guard let path = Git.Path(rawValue: Swift.String(file.dropFirst(prefix.count))) else { continue }
                    counts[Self.key(finding.rule, path), default: 0] += 1
                    rules[path.description, default: [:]][finding.rule.token, default: 0] += 1
                }
                var excused: Swift.Set<Swift.String> = []
                for finding in measurement.suppressions {
                    guard let file = finding.diagnostic.location.file.path?.string, file.hasPrefix(prefix) else { continue }
                    guard let path = Git.Path(rawValue: Swift.String(file.dropFirst(prefix.count))) else { continue }
                    excused.insert(Self.key(finding.rule, path))
                }

                if narrow != nil {
                    let repairable = measurement.repairs.contains { evidence in
                        guard case .edits = evidence.disposition, evidence.file.hasPrefix(prefix),
                            wanted.isEmpty ? !Rule.Source.Bundle.asked.contains(evidence.rule.token) : wanted.contains(evidence.rule.token)
                        else { return false }
                        guard let file = Git.Path(rawValue: Swift.String(evidence.file.dropFirst(prefix.count))) else { return false }
                        return selected(file) && (counts[Self.key(evidence.rule, file)] ?? 0) > 0
                    }
                    guard repairable else { break }
                    narrow = nil
                    continue
                }

                var reverted = false
                for edit in pending {
                    let after = edit.changes.keys.compactMap(Git.Path.init(rawValue:)).reduce(0) { $0 + (counts[Self.key(edit.rule, $1)] ?? 0) }
                    var others: [Swift.String: Swift.Int] = [:]
                    for path in edit.changes.keys {
                        for (rule, count) in rules[path] ?? [:] { others[rule, default: 0] += count }
                    }
                    let traded = others.contains { $0.value > (edit.others[$0.key] ?? 0) }
                    guard after >= edit.before || traded else {
                        for path in edit.changes.keys.sorted() {
                            let original = edit.snapshot[path].flatMap { $0 }
                            let replacement = edit.changes[path].flatMap { $0 }
                            repairs.append(
                                .init(
                                    rule: edit.rule.token,
                                    file: try Self.tracked(path),
                                    lines: Rule.Source.Repaired.Repair.lines(before: original, after: replacement)
                                )
                            )
                        }
                        continue
                    }
                    for (path, contents) in edit.snapshot {
                        try Self.stage(contents, at: try Self.tracked(path), in: staged)
                        state[path] = contents
                    }
                    refused.insert(edit.identity)
                    declined[edit.file.description] =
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
                let proposals = measurement.repairs.filter { evidence in
                    wanted.isEmpty ? !Rule.Source.Bundle.asked.contains(evidence.rule.token) : wanted.contains(evidence.rule.token)
                }
                .sorted { ($0.file, $0.rule.token) < ($1.file, $1.rule.token) }
                for evidence in proposals {
                    guard case .edits(let edits) = evidence.disposition, evidence.file.hasPrefix(prefix) else {
                        continue
                    }
                    let file = Swift.String(evidence.file.dropFirst(prefix.count))
                    guard let tracked = Git.Path(rawValue: file), selected(tracked) else { continue }
                    let key = Self.key(evidence.rule, tracked)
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
                    let unparsed = changes.keys.filter { path in
                        guard let replacement = changes[path].flatMap({ $0 }) else { return false }
                        return !Self.parses(replacement) && (state[path].map(Self.parses) ?? true)
                    }
                    if let broken = unparsed.min() {
                        refused.insert(identity)
                        declined[file] = Self.unparsed(rule: evidence.rule.token, file: try Self.tracked(broken))
                        continue
                    }
                    if let reason = refusal(of: changes, in: state, rule: evidence.rule.token) {
                        refused.insert(identity)
                        declined[file] = reason
                        continue
                    }
                    guard touched.isDisjoint(with: changes.keys) else { continue }
                    touched.formUnion(changes.keys)
                    var snapshot: [Swift.String: [Swift.UInt8]?] = [:]
                    for (path, contents) in changes {
                        snapshot[path] = .some(state[path])
                        try Self.stage(contents, at: try Self.tracked(path), in: staged)
                        state[path] = contents
                    }
                    pending.append(
                        .init(
                            rule: evidence.rule,
                            file: tracked,
                            identity: identity,
                            before: changes.keys.compactMap(Git.Path.init(rawValue:)).reduce(0) { $0 + (counts[Self.key(evidence.rule, $1)] ?? 0) },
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

            governed = governed.filter { Git.Path(rawValue: $0).map(selected) ?? false }
            if wanted.isEmpty, let engine = profile.engines.first(where: { $0.id == swiftLint }), !governed.isEmpty {
                let correctable = engine.rules.filter { policy.lint.correctable.contains($0) }
                let found = await process.run(
                    engine.executable,
                    [
                        "lint", "--quiet", "--no-cache", "--silence-deprecation-warnings", "--reporter", "json",
                        "--config", engine.configuration.path.description,
                    ]
                        + correctable.flatMap { ["--only-rule", $0.token] }
                        + governed.map { prefix + $0 },
                    scratch.description,
                    engine.environment
                )
                let correcting = Self.rules(in: found.output, prefix: prefix)
                for path in governed where correcting[path]?.contains("invisible_character") == true {
                    guard let contents = state[path] else { continue }
                    let escaped = Rule.Source.Literals.escaped(contents)
                    guard escaped != contents, !changes(contents, to: escaped) else { continue }
                    try Self.stage(escaped, at: try Self.tracked(path), in: staged)
                    repairs.append(
                        .init(
                            rule: "invisible_character",
                            file: try Self.tracked(path),
                            lines: Rule.Source.Repaired.Repair.lines(before: contents, after: escaped)
                        )
                    )
                    state[path] = escaped
                }
                let corrected = await correct(correctable.map(\.token), in: governed.map { prefix + $0 }, under: scratch, with: engine)
                if corrected.status == 0 {
                    for path in governed {
                        guard case .success(var contents) = staged.read(path), state[path] != contents else {
                            continue
                        }
                        var tokens = correcting[path] ?? []
                        let altered = Rule.Source.Literals.altered(state[path] ?? [], to: contents)
                        if altered || changes(state[path], to: contents) {
                            let single = try await correct(
                                tokens,
                                from: state[path] ?? [],
                                at: try Self.tracked(path),
                                staged: staged,
                                prefix: prefix,
                                under: scratch,
                                with: engine
                            )
                            let dropped = tokens.filter { !single.tokens.contains($0) }.joined(separator: ", ")
                            declined[path] = altered ? Self.altering(rule: dropped) : Self.kept(rule: dropped)
                            contents = single.contents
                            tokens = single.tokens
                            guard state[path] != contents else { continue }
                        }
                        if !Self.parses(contents), state[path].map(Self.parses) ?? true {
                            try Self.stage(state[path], at: try Self.tracked(path), in: staged)
                            declined[path] = Self.unparsed(
                                rule: tokens.isEmpty ? "swiftlint" : tokens.joined(separator: ", "),
                                file: try Self.tracked(path)
                            )
                            continue
                        }
                        repairs.append(
                            .init(
                                rule: tokens.isEmpty ? "swiftlint" : tokens.joined(separator: ", "),
                                file: try Self.tracked(path),
                                lines: Rule.Source.Repaired.Repair.lines(before: state[path], after: contents)
                            )
                        )
                        state[path] = contents
                    }
                } else {
                    declined["swiftlint --fix"] =
                        "SwiftLint corrected nothing: status \(corrected.status): \(corrected.diagnostics)"
                }
                let linted = await process.run(
                    engine.executable,
                    [
                        "lint", "--quiet", "--no-cache", "--silence-deprecation-warnings", "--reporter", "json",
                        "--config", engine.configuration.path.description,
                    ]
                        + engine.rules.flatMap { ["--only-rule", $0.token] }
                        + governed.map { prefix + $0 },
                    scratch.description,
                    engine.environment
                )
                for (path, disables) in Self.superfluousDisables(in: linted.output, prefix: prefix) {
                    guard let tracked = Git.Path(rawValue: path), selected(tracked), let contents = state[path] else { continue }
                    let text = Swift.String(decoding: contents, as: Swift.UTF8.self)
                    let mended = Swift.Array(Self.withoutSuperfluousDisables(text, disables).utf8)
                    guard mended != contents else { continue }
                    guard Self.parses(mended) || !Self.parses(contents) else {
                        declined[path] = Self.unparsed(rule: "superfluous_disable_command", file: tracked)
                        continue
                    }
                    repairs.append(
                        .init(
                            rule: "superfluous_disable_command",
                            file: tracked,
                            lines: Rule.Source.Repaired.Repair.lines(before: contents, after: mended)
                        )
                    )
                    try Self.stage(mended, at: tracked, in: staged)
                    state[path] = mended
                }
            }

            var operations: [Rule::Rule.Source.Repair.Operation] = []
            var postconditions: [Rule::Rule.Source.Repair.Postcondition] = []
            var rewritten: [Swift.String] = []
            var deleted: [Swift.String] = []
            var moved: [Rule.Source.Repaired.Moved] = []
            var created = state.keys.filter { originals[$0] == nil }.sorted()
            var createdByContents = Swift.Dictionary(grouping: created) { state[$0] }.mapValues { $0[...] }
            for path in originals.keys.sorted() {
                guard let original = originals[path] else { continue }
                let tracked = try Self.tracked(path)
                guard let contents = state[path] else {
                    postconditions.append(.absent(path: path))
                    if let destination = createdByContents[original]?.popFirst() {
                        created.removeAll { $0 == destination }
                        operations.append(.move(from: path, to: destination, expected: Self.digest(original)))
                        postconditions.append(.file(path: destination, digest: Self.digest(original)))
                        moved.append(.init(from: path, to: destination))
                    } else {
                        operations.append(.delete(path: tracked, expected: Self.digest(original)))
                        deleted.append(path)
                    }
                    continue
                }
                guard contents != original else { continue }
                operations.append(.rewrite(path: tracked, expected: Self.digest(original), replacement: contents))
                postconditions.append(.file(path: path, digest: Self.digest(contents)))
                rewritten.append(path)
            }
            for path in created {
                guard let contents = state[path] else { continue }
                operations.append(.create(path: try Self.tracked(path), contents: contents))
                postconditions.append(.file(path: path, digest: Self.digest(contents)))
            }
            let refusals = declined.map { Rule.Source.Repaired.Declined(file: $0.key, reason: $0.value) }
            guard !operations.isEmpty else { return .init(rewritten: [], declined: refusals) }
            let written = Swift.Set(rewritten + created + deleted + moved.flatMap { [$0.from, $0.to] })

            let sources = Rule::Rule.Source.Files.digest(
                subject.paths(of: .swift).map { .init(path: $0, contents: originals[$0.description] ?? []) }
            )
            let applied = Rule::Rule.Source.Repair.Transaction().apply([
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
            return .init(
                rewritten: rewritten,
                added: created,
                deleted: deleted,
                moved: moved,
                declined: refusals,
                repairs: repairs.filter { written.contains($0.file.description) }
            )
        }
    }

    extension Rule.Source.Application {
        private func correct(
            _ rules: [Swift.String],
            in files: [Swift.String],
            under scratch: File.Directory,
            with engine: Rule::Rule.Source.Profile.Engine
        ) async -> Rule::Rule.Source.Engine.Process.Result {
            await process.run(
                engine.executable,
                [
                    "lint", "--fix", "--quiet", "--no-cache", "--silence-deprecation-warnings",
                    "--config", engine.configuration.path.description,
                ]
                    + rules.flatMap { ["--only-rule", $0] }
                    + files,
                scratch.description,
                engine.environment
            )
        }

        private func correct(
            _ rules: [Swift.String],
            from original: [Swift.UInt8],
            at path: Git.Path,
            staged: Rule::Rule.Source.Repair.Disk,
            prefix: Swift.String,
            under scratch: File.Directory,
            with engine: Rule::Rule.Source.Profile.Engine
        ) async throws(Rule.Error) -> (contents: [Swift.UInt8], tokens: [Swift.String]) {
            var kept = original
            var tokens: [Swift.String] = []
            try Self.stage(kept, at: path, in: staged)
            for rule in rules {
                let corrected = await correct([rule], in: [prefix + path.description], under: scratch, with: engine)
                guard corrected.status == 0, case .success(let contents) = staged.read(path.description),
                    !changes(original, to: contents), !Rule.Source.Literals.altered(original, to: contents)
                else {
                    try Self.stage(kept, at: path, in: staged)
                    continue
                }
                kept = contents
                tokens.append(rule)
            }
            return (kept, tokens)
        }

        private func refusal(
            of changes: [Swift.String: [Swift.UInt8]?],
            in state: [Swift.String: [Swift.UInt8]],
            rule: Swift.String
        ) -> Swift.String? {
            guard let upstream else { return nil }
            if let gone = changes.filter({ $0.value == nil }).keys.sorted().first(where: upstream.files.contains) {
                return "the repair of '\(rule)' would take \(gone) away, a file of the fork's upstream, and was not applied"
            }
            if let kept = changes.keys.sorted().first(where: upstream.kept.contains) {
                return "the repair of '\(rule)' would change \(kept), which the fork keeps as its upstream has it, and was not applied"
            }
            func text(_ bytes: [Swift.UInt8]) -> Swift.String { Swift.String(decoding: bytes, as: Swift.UTF8.self) }
            let lost = Rule.Source.Surface.lost(
                from: changes.keys.compactMap { state[$0].map(text) },
                to: changes.values.compactMap { $0.map(text) },
                in: upstream
            )
            return lost.isEmpty ? nil : Self.kept(rule: rule)
        }
    }

    extension Rule.Source.Application {
        private struct Edit {
            let rule: Rule::Rule.Source.Check.ID
            let file: Git.Path
            let identity: Swift.String
            let before: Swift.Int
            let others: [Swift.String: Swift.Int]
            let changes: [Swift.String: [Swift.UInt8]?]
            let snapshot: [Swift.String: [Swift.UInt8]?]
        }

        private static func key(_ rule: Rule::Rule.Source.Check.ID, _ file: Git.Path) -> Swift.String {
            rule.token + "\u{0}" + file.description
        }

        private static func reasons(_ reasons: [Rule::Rule.Source.Reason]) -> Swift.String {
            reasons.map { "\($0.code): \($0.detail)" }.joined(separator: "; ")
        }

        private static func digest(_ contents: [Swift.UInt8]) -> Swift.String {
            NIST.FIPS.`180-4`.SHA256.digest(contents.map(Byte.init(_:))).hex
        }

        private static func digest(of state: [Swift.String: [Swift.UInt8]]) -> Swift.String {
            var text = ""
            for path in state.keys.sorted() {
                text += path + "\u{0}" + digest(state[path] ?? []) + "\n"
            }
            return digest(Swift.Array(text.utf8))
        }

        static func altering(rule: Swift.String) -> Swift.String {
            "the repair of '\(rule)' would change what a string literal holds and was not applied"
        }

        static func parses(_ contents: [Swift.UInt8]) -> Swift.Bool {
            !SwiftParser.Parser.parse(source: Swift.String(decoding: contents, as: Swift.UTF8.self)).hasError
        }

        static func unparsed(rule: Swift.String, file: Git.Path) -> Swift.String {
            "the repair of '\(rule)' left \(file) with Swift that does not parse and was taken back"
        }

        private static func stage(
            _ contents: [Swift.UInt8]?,
            at path: Git.Path,
            in staged: Rule::Rule.Source.Repair.Disk
        ) throws(Rule.Error) {
            let file = path.description
            let result: Result<Void, Rule::Rule.Source.Reason> =
                if let contents {
                    staged.write(file, contents)
                } else if staged.exists(file) {
                    staged.delete(file)
                } else {
                    .success(())
                }
            if case .failure(let reason) = result {
                throw .filesystem("cannot stage \(path): \(reason.detail)")
            }
        }

        static func changes(
            of edits: [Rule::Rule.Source.Repair.Evidence.Edit],
            prefix: Swift.String,
            in state: [Swift.String: [Swift.UInt8]]
        ) -> Result<[Swift.String: [Swift.UInt8]?], Rule.Source.Repaired.Refusal> {
            var changes: [Swift.String: [Swift.UInt8]?] = [:]
            func current(_ path: Git.Path) -> [Swift.UInt8]? {
                if let change = changes[path.description] { return change }
                return state[path.description]
            }
            func relative(_ text: Swift.String) -> Git.Path? {
                let relative = text.hasPrefix(prefix) ? Swift.String(text.dropFirst(prefix.count)) : text
                guard relative.hasSuffix(".swift") else { return nil }
                return Git.Path(rawValue: relative)
            }
            func free(_ path: Git.Path) -> Swift.Bool {
                guard current(path) == nil else { return false }
                let folded = path.description.lowercased().split(separator: "/")
                func clashes(_ other: Swift.String) -> Swift.Bool {
                    let components = other.lowercased().split(separator: "/")
                    guard components != folded else { return true }
                    return folded.count > 2 && components.count > 2 && components.last == folded.last
                        && components.prefix(2).elementsEqual(folded.prefix(2))
                }
                return !state.keys.contains { Git.Path(rawValue: $0).flatMap(current) != nil && clashes($0) }
                    && !changes.contains { $0.value != nil && clashes($0.key) }
            }
            for edit in edits {
                switch edit {
                case .rewrite(let path, let contents):
                    guard let path = relative(path) else { return .failure(.init("\(path) is no source file of the package")) }
                    guard current(path) != nil else { return .failure(.init("\(path) is not there to rewrite")) }
                    changes[path.description] = .some(Swift.Array(contents.utf8))

                case .create(let path, let contents):
                    guard let path = relative(path) else { return .failure(.init("\(path) is no source file of the package")) }
                    guard free(path) else { return .failure(.init("\(path) is there already")) }
                    changes[path.description] = .some(Swift.Array(contents.utf8))

                case .move(let from, let to):
                    guard let from = relative(from), let to = relative(to) else {
                        return .failure(.init("\(from) or \(to) is no source file of the package"))
                    }
                    guard let contents = current(from) else { return .failure(.init("\(from) is not there to move")) }
                    changes[from.description] = .some(nil)
                    guard free(to) else { return .failure(.init("\(to) is there already")) }
                    changes[to.description] = .some(contents)

                case .delete(let path):
                    guard let path = relative(path) else { return .failure(.init("\(path) is no source file of the package")) }
                    guard current(path) != nil else { return .failure(.init("\(path) is not there to remove")) }
                    changes[path.description] = .some(nil)
                }
            }
            return .success(changes)
        }
    }

    extension Rule.Source.Application {
        fileprivate static func tracked(_ text: Swift.String) throws(Rule.Error) -> Git.Path {
            guard let tracked = Git.Path(rawValue: text) else {
                throw .filesystem("a repaired file is not a path Git can track: \(text)")
            }
            return tracked
        }
    }
#endif
