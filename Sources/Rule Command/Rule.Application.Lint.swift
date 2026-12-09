public import Command
import Console
import Diagnostic
import Environment
import File_System
import Git
import GitHub
import JSON
import Process
public import Rule
import Rule_Repository_Policy
import Rule_Source
import Rule_Source_Policy
import Rule_Source_Workspace
import Source_Measurement
import Source_Report
import Thread

extension Rule.Application {
    /// `rule codes lint` — the source lint of the package in the current
    /// directory, as `Quality · source` runs it, without being told what the
    /// package is.
    ///
    /// The repository is read from the `origin` remote and the revision from
    /// `HEAD`; the working tree is linted as it is, committed or not. Its
    /// class, which picks the rules, and whether it is public come from its
    /// row in rule.codes' inventory. The
    /// tools are the ones the source policy pins for this platform, fetched
    /// once into a directory shared between packages and checked against
    /// their digests on every run. With `--fix`, what `Source.Repair` can
    /// rewrite is rewritten first, and what is left is reported.
    public struct Lint: Sendable, Command::Command.`Protocol` {
        public var fix: Swift.Bool
        public var changed: Swift.Bool
        public var report: Swift.String
        public var rules: Swift.Bool
        public var kind: Swift.String
        public var inventory: Swift.String
        public var `class`: Swift.String

        public init(
            fix: Swift.Bool = false,
            changed: Swift.Bool = false,
            report: Swift.String = "",
            rules: Swift.Bool = false,
            kind: Swift.String = "",
            inventory: Swift.String = "",
            class: Swift.String = ""
        ) {
            self.fix = fix
            self.changed = changed
            self.report = report
            self.rules = rules
            self.kind = kind
            self.inventory = inventory
            self.class = `class`
        }
    }
}

extension Rule.Application.Lint {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "lint",
            abstract: "Lint the package in the current directory as Quality · source does.",
            discussion: """
                Run it in a package directory of a Git checkout. Each finding is one line: \
                location, severity, rule and message; errors come last, then every rule over \
                the repository's limit, then the outcome. The exit status is the one a strict \
                CI run would give: 0 when Quality · source would pass, 1 when it would fail \
                (an error, or a rule over its limit), 2 when the lint could not be completed. \
                --fix first applies the repairs the linter's rules propose (a rewrite, a new file, \
                a rename), round after round until none is left, then SwiftLint's own corrections, \
                then what swift-format can repair (spacing, indentation, import order). A repair \
                that clears no finding is taken back; what no repair decides is still reported. \
                --report also writes the JSON report CI keeps as quality-report. \
                --rules lints nothing: it prints every rule of the package's bundle, as the pinned \
                swift-linter states it, with the rule's id, its statement in one sentence and one \
                example of code that passes. Read it before you write. --kind keeps the rules that \
                give findings in that kind of file: manifest, source or test. \
                The rules follow the class of the repository that origin names, as its row in rule.codes' \
                inventory states it; the inventory is fetched from rule.codes, or read from --inventory. A \
                repository the inventory does not hold, such as a private product, is linted as not public, \
                under the class --class gives; without --class, under the rule bundle. Its class comes from the \
                signed-in tool census_placement.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Flag(
                \.fix,
                name: .long(.literal("fix")),
                help: .init(abstract: "Rewrite what Source Repair can before reporting.")
            )
            Command::Command.Flag(
                \.changed,
                name: .long(.literal("changed")),
                help: .init(abstract: "Lint (and with --fix, repair) only Swift files changed in the working tree.")
            )
            Command::Command.Option(
                \.report,
                name: .long(.literal("report")),
                placeholder: "file",
                help: .init(abstract: "Also write the JSON report to this file.")
            )
            Command::Command.Flag(
                \.rules,
                name: .long(.literal("rules")),
                help: .init(abstract: "Print the rules, each with one example that passes, and lint nothing.")
            )
            Command::Command.Option(
                \.kind,
                name: .long(.literal("kind")),
                placeholder: "manifest|source|test",
                help: .init(abstract: "With --rules, only the rules for this kind of file.")
            )
            Command::Command.Option(
                \.inventory,
                name: .long(.literal("inventory")),
                placeholder: "file",
                help: .init(abstract: Rule::Rule.Inventory.help)
            )
            Command::Command.Option(
                \.class,
                name: .long(.literal("class")),
                placeholder: "class",
                help: .init(abstract: "The class of a repository that rule.codes' inventory does not hold, from census_placement.")
            )
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule::Rule.Error) {
            code = try await outcome()
        } catch {
            Console.Output.error("rule codes lint: \(error)\n")
            code = 2
        }
        Process.Exit.normal(code)
    }

    /// The standing of `repository`: its row in `inventory`, or, when the inventory holds none, not public and of
    /// the class `stated`, with the line that says so. A package nested in the repository, such as a product's app
    /// or server leaf, has the repository's standing, because origin names the repository.
    static func standing(
        of repository: Swift.String,
        in inventory: Rule::Rule.Inventory,
        stated: Swift.String
    ) -> (standing: Rule::Rule.Repository.Standing, line: Swift.String?) {
        let row = inventory[repository]
        let standing = Rule::Rule.Repository.Standing(row, stated: stated)
        guard row == nil, stated.isEmpty else { return (standing, nil) }
        return (
            standing,
            "rule codes lint: \(repository) is not in rule.codes' public inventory, so it lints under the rule bundle; "
                + "its class comes from the signed-in tool census_placement: pass it as --class <class>"
        )
    }

    /// Lints the package in the current directory, prints the lines and
    /// returns the exit status.
    private func outcome() async throws(Rule::Rule.Error) -> Swift.Int32 {
        let selected = try Self.selection(rules: rules, kind: kind, fix: fix, report: report)
        let root: File.Path
        do throws(File.System.Canonical.Error) {
            root = try File.System.Canonical.resolve(".")
        } catch {
            throw .filesystem("cannot resolve the current directory: \(error)")
        }
        guard File.Directory(root)[file: File.Path.Component(unchecked: "Package.swift")].stat.isFile else {
            throw .configuration("run it in a package directory; \(root) has no Package.swift")
        }
        let git = Git.Client()
        let remote: Swift.String
        let revision: Swift.String
        let statusEntries: [Git.Status.Entry]
        do throws(Git.Client.Error) {
            remote = try git.remote("origin", at: root)
            revision = try git.head(at: root).description
            statusEntries = try git.status(at: root)
        } catch {
            throw .repository("cannot read the Git checkout at \(root): \(error)")
        }
        let uncommitted = !statusEntries.isEmpty
        guard let repository = Rule::Rule.Source.Workspace.repository(remote: remote) else {
            throw .repository("cannot tell the repository from origin's URL \(remote); expected …/owner/name")
        }
        let changedPaths: [Swift.String]?
        if changed {
            var selectedPaths: [Swift.String] = []
            for entry in statusEntries {
                let relative = Swift.String(decoding: entry.path, as: Swift.UTF8.self)
                guard relative.hasSuffix(".swift") else { continue }
                if let parsed = try? File.Path(relative), File(root / parsed).stat.isFile {
                    selectedPaths.append(relative)
                }
            }
            if selectedPaths.isEmpty {
                print("rule codes lint: \(repository)@\(revision.prefix(12)), changed files: clean; Quality · source would pass (exit 0)")
                return 0
            }
            changedPaths = selectedPaths
        } else {
            changedPaths = nil
        }
        let (standing, line) = Self.standing(
            of: "\(repository)",
            in: try await Rule::Rule.Inventory.obtain(inventory),
            stated: self.class
        )
        if let line { print(line) }
        let bundle = try Rule::Rule.Source.Application.bundle(
            Rule::Rule.Repository.Coordinate.bundle(kind: standing.kind)
        )
        let identity = "\(repository)@\(revision)"
        let tools = Rule::Rule.Source.Application.tools(
            cache: Environment.read("XDG_CACHE_HOME"),
            home: Environment.read("HOME")
        )
        let application = Rule::Rule.Source.Application(standing: standing)
        var subject =
            if let changedPaths {
                try Rule::Rule.Source.Workspace.subject(identity: identity, root: "\(root)", paths: changedPaths)
            } else {
                try Rule::Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
            }
        let linter = try Rule::Rule.Source.Application.Executable.running()
        var preparation = try await application.prepare(subject: subject, tools: tools, linter: linter)
        if rules {
            let listed = try await application.rules(
                subject: subject,
                bundle: bundle,
                kind: selected,
                preparation: preparation
            )
            print(listed, terminator: listed.hasSuffix("\n") ? "" : "\n")
            print("rule codes lint: \(repository): the rules above are what Quality · source lints with; nothing was linted")
            return 0
        }
        var lines: [Swift.String] = []
        if fix {
            let paths: [Swift.String]
            if let changedPaths {
                paths = changedPaths
            } else {
                do throws(Git.Client.Error) { paths = try git.paths(at: root) } catch {
                    throw .repository("cannot list the files of the Git checkout at \(root): \(error)")
                }
            }
            let mended = try await application.mend(
                subject: subject,
                bundle: bundle,
                paths: paths,
                preparation: preparation
            )
            lines += Self.lines(mended)
            let gone = mended.deleted + mended.moved.map(\.from)
            if !gone.isEmpty {
                try await application.unlist(gone, root: "\(root)", git: git.executable)
                lines.append(
                    "rule codes lint: the repair moved or removed \(gone.count) files and took their old paths out "
                        + "of Git's index; `git status` shows them"
                )
            }
            if mended.changed {
                subject =
                    if let changedPaths {
                        try Rule.Source.Workspace.subject(identity: identity, root: "\(root)", paths: changedPaths)
                    } else {
                        try Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
                    }
                preparation = try await application.prepare(subject: subject, tools: tools, linter: linter)
            }
            let repaired = try await application.repair(subject: subject, bundle: bundle, preparation: preparation)
            lines += Self.lines(repaired)
            if repaired.changed {
                subject =
                    if let changedPaths {
                        try Rule.Source.Workspace.subject(identity: identity, root: "\(root)", paths: changedPaths)
                    } else {
                        try Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
                    }
                preparation = try await application.prepare(subject: subject, tools: tools, linter: linter)
            }
        }
        let measured = try await application.measure(
            subject: subject,
            bundle: bundle,
            preparation: preparation
        )
        let bytes = measured.json.serialize(keys: true ? .sorted : .preserved)
        let parsed: Rule::Rule.Source.Report
        do throws(JSON.Error) {
            parsed = try .init(jsonString: bytes)
        } catch {
            throw .configuration("source report serialization did not parse: \(error)")
        }
        if !report.isEmpty {
            let file: File
            do throws(File.Path.Error) {
                file = File(try File.Path(report))
            } catch {
                throw .configuration("--report \(report) is not a path: \(error)")
            }
            do throws(Either<Kernel.Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                try await file.write.atomic(bytes + "\n", on: .shared)
            } catch {
                throw .filesystem("cannot write the report to \(report): \(error)")
            }
        }
        var overruns: [Swift.String] = []
        if !changed, Rule::Rule.Source.Report.Status(parsed, expected: parsed.commitment) != .unmeasured {
            let measurer = Rule::Rule.Source.Application.measurer(of: preparation, bundle: bundle)
            let counts = Rule::Rule.CI.Command.Source.Ratchet.counts(parsed)
            if !uncommitted && !fix {
                Rule::Rule.CI.Command.Source.Record.keep(
                    counts,
                    of: repository,
                    at: revision,
                    measurer: measurer,
                    in: tools
                )
            }
            do throws(Rule::Rule.Error) {
                let ratchet = try await Rule::Rule.CI.Command.Source.Baseline.overruns(
                    repository: repository,
                    revision: revision,
                    counts: counts,
                    bundle: bundle,
                    measurer: measurer,
                    xcodeApplication: nil,
                    tools: tools,
                    linter: linter,
                    standing: standing
                )
                overruns = ratchet.failing
                lines += ratchet.notes
            } catch {
                lines.append("ratchet: nothing was compared: \(error)")
            }
        }
        let code = Rule::Rule.CI.Command.Source.Policy.strict.code(
            status: Rule::Rule.Source.Report.Status(parsed, expected: parsed.commitment),
            errors: parsed.errors || !overruns.isEmpty
        )
        lines += Self.lines(
            parsed,
            root: "\(root)",
            overruns: overruns,
            subject: "\(repository)@\(revision.prefix(12))" + (uncommitted || fix ? ", working tree" : ""),
            exitCode: code
        )
        for line in lines { print(line) }
        return code
    }

    /// The kind of file `--kind` names, or `nil` for every rule. `--kind`
    /// belongs to `--rules`, and `--rules` goes with neither `--fix` nor
    /// `--report`, since it lints nothing.
    static func selection(
        rules: Swift.Bool,
        kind: Swift.String,
        fix: Swift.Bool,
        report: Swift.String
    ) throws(Rule::Rule.Error) -> Rule::Rule.Source.Kind? {
        guard rules else {
            guard kind.isEmpty else { throw .configuration("--kind goes with --rules") }
            return nil
        }
        guard !fix, report.isEmpty else {
            throw .configuration("--rules lints nothing, so it takes neither --fix nor --report")
        }
        guard !kind.isEmpty else { return nil }
        guard let selected = Rule::Rule.Source.Kind(rawValue: kind) else {
            let kinds = Rule::Rule.Source.Kind.allCases.map { "\($0)" }.joined(separator: ", ")
            throw .configuration("--kind \(kind) is no kind of file; it is one of \(kinds)")
        }
        return selected
    }

    /// The lines `rule codes lint --fix` prints for what a repair did: one
    /// for each file it rewrote, made, moved or removed, then one for each
    /// file it left as it was, with the reason.
    static func lines(_ repaired: Rule.Source.Repaired) -> [Swift.String] {
        repaired.rewritten.map { "fixed: \($0)" }
            + repaired.added.map { "fixed: \($0) (new file)" }
            + repaired.moved.map { "fixed: \($0.from) -> \($0.to)" }
            + repaired.deleted.map { "fixed: \($0) (removed, its text is in another file)" }
            + repaired.declined.map { "not fixed: \($0.file): \($0.reason)" }
    }

    /// The lines `rule codes lint` prints for `report`: one per finding as
    /// `location: severity: [engine rule] message`, with paths relative to
    /// `root`, warnings and notes before errors so the errors end the list;
    /// then each rule over its limit; then the outcome.
    static func lines(
        _ report: Rule::Rule.Source.Report,
        root: Swift.String,
        overruns: [Swift.String],
        subject: Swift.String,
        exitCode: Swift.Int32
    ) -> [Swift.String] {
        let status = Rule::Rule.Source.Report.Status(report, expected: report.commitment)
        if case .unmeasured = status {
            return Rule::Rule.CI.Command.Source.summary(report, exitCode: exitCode, limit: .max)
                .map { $0.replacing("rule codes ci source:", with: "rule codes lint: \(subject):", maxReplacements: 1) }
        }
        let prefix = root.hasSuffix("/") ? root : root + "/"
        func relative(_ path: Swift.String) -> Swift.String {
            path.hasPrefix(prefix) ? Swift.String(path.dropFirst(prefix.count)) : path
        }
        var findings: [(error: Swift.Bool, file: Swift.String, record: Diagnostic.Record, text: Swift.String)] = []
        var counts: (errors: Swift.Int, warnings: Swift.Int, notes: Swift.Int) = (0, 0, 0)
        for measurement in report.measurements {
            guard case .findings(let found) = measurement.verdict else { continue }
            for finding in found {
                let diagnostic = finding.diagnostic
                let file = relative(diagnostic.location.file.path ?? diagnostic.location.file.id)
                switch diagnostic.severity {
                case .error: counts.errors += 1
                case .warning: counts.warnings += 1
                default: counts.notes += 1
                }
                findings.append(
                    (
                        diagnostic.severity == .error,
                        file,
                        diagnostic,
                        "\(file):\(diagnostic.location.line):\(diagnostic.location.column): \(diagnostic.severity): "
                            + "[\(measurement.engine.token) \(finding.rule.token)] \(diagnostic.message)"
                    )
                )
            }
        }
        findings.sort { first, second in
            if first.error != second.error { return second.error }
            if first.file != second.file { return first.file < second.file }
            if first.record != second.record { return first.record < second.record }
            return first.text < second.text
        }
        var lines = findings.map(\.text)
        for evidence in report.artifactEvidence {
            guard case .findings(let reasons) = evidence.verdict else { continue }
            counts.errors += reasons.count
            lines += reasons.map { "\(evidence.artifact.path): error: [\(evidence.predicate.token)] \($0.code): \($0.detail)" }
        }
        for evidence in report.controlEvidence {
            guard case .findings(let reasons) = evidence.verdict else { continue }
            counts.errors += reasons.count
            lines += reasons.map { "control \(evidence.identity): error: \($0.code): \($0.detail)" }
        }
        lines += overruns
        let total = counts.errors + counts.warnings + counts.notes
        let outcome = exitCode == 0 ? "Quality · source would pass" : "Quality · source would fail"
        if total == 0 && overruns.isEmpty {
            lines.append("rule codes lint: \(subject): clean; \(outcome) (exit \(exitCode))")
        } else {
            lines.append(
                "rule codes lint: \(subject): \(counts.errors) errors, \(counts.warnings) warnings, \(counts.notes) notes, "
                    + "\(overruns.count) rules over their limit; \(outcome) (exit \(exitCode))"
            )
        }
        return lines
    }
}
