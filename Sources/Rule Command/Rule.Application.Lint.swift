#if Command
    package import Command
    import Console
    import Diagnostic
    import Environment
    import File_System
    import Git
    import Git_Client
    import JSON
    import Process
    package import Rule
    import Rule_Compare
    import Rule_Fork
    import Rule_Repository_Policy
    import Rule_Source
    import Rule_Source_Policy
    import Rule_Source_Workspace
    import Source_Measurement
    import Source_Report
    import Thread

    extension Rule.Application {
        package struct Lint: Sendable, Command::Command.`Protocol` {
            package var fix: Swift.Bool
            package var changed: Swift.Bool
            package var rule: Swift.String
            package var report: Swift.String
            package var rules: Swift.Bool
            package var kind: Swift.String
            package var inventory: Swift.String
            package var roles: Swift.String
            package var `class`: Swift.String

            package init(
                fix: Swift.Bool = false,
                changed: Swift.Bool = false,
                rule: Swift.String = "",
                report: Swift.String = "",
                rules: Swift.Bool = false,
                kind: Swift.String = "",
                inventory: Swift.String = "",
                roles: Swift.String = "",
                class: Swift.String = ""
            ) {
                self.fix = fix
                self.changed = changed
                self.rule = rule
                self.report = report
                self.rules = rules
                self.kind = kind
                self.inventory = inventory
                self.roles = roles
                self.class = `class`
            }
        }
    }

    extension Rule.Application.Lint {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "lint",
                abstract: "Lint the package in the current directory as Quality · source does.",
                discussion: """
                    Run it in a package directory of a Git checkout. It lints the working tree and leaves out \
                    every package nested in the folder: a product's root and each leaf get a run of their own. \
                    Each finding is one line: \
                    location, severity, rule and message; errors come last, then every rule over \
                    the repository's limit, then the outcome. The exit status is the one a strict \
                    CI run would give: 0 when Quality · source would pass, 1 when it would fail \
                    (an error, or a rule over its limit), 2 when the lint could not be completed: UNMEASURED, never \
                    clean. The message of every commit that is not yet on the remote is read too, merges aside: a first \
                    line over 72 characters, a second line that is not empty, or a body over five lines is an error. \
                    A rule's limit is its number of findings at the first parent of HEAD. A repository's own CI \
                    does not lint: a public repository's lint of record is the sweep's, a private one's a local run at \
                    the pushed head. \
                    --fix first applies the repairs the linter's rules propose (a rewrite, a new file, \
                    a rename), round after round until none is left, then SwiftLint's own corrections, \
                    then what swift-format can repair (spacing, indentation, import order). A repair \
                    that clears no finding is taken back; what no repair decides is still reported. \
                    A repair that rewrites whole test files runs only when --rule names its rule; --fix alone never \
                    runs it. With --rule, only the repairs of the named rules run, then swift-format's: \
                    --fix --rule "suite per file, test run trait". \
                    --report also writes the JSON report CI keeps as quality-report. \
                    --rules lints nothing: it prints every rule of the package's bundle, as the pinned \
                    swift-linter states it, with the rule's id, its statement in one sentence and one \
                    example of code that passes. Read it before you write. --kind keeps the rules that \
                    give findings in that kind of file: manifest, source or test. \
                    The rules follow the class of the repository that origin names, as its row in rule.codes' \
                    inventory states it (a library's atom or composition as census computed it); the inventory is fetched from rule.codes, or read from --inventory. When \
                    the inventory does not hold origin's owner/name, such as after a move to another organization, \
                    the repository of that name in the inventory is linted, and a line names it. A \
                    repository the inventory does not hold, such as a private product, is linted as not public, \
                    under the class --class gives; without --class, under the rule bundle, and a line says so. \
                    --class gives a class of a repository that is no library, from the signed-in tool census_placement: \
                    a library's class is atom or composition as census computed it, or the class census states, and \
                    is never taken from the caller. --class is needed for a private product: the rule bundle has no \
                    SQL rules, so without --class product its SQL findings do not show. A library census has computed \
                    no class for is linted under no class, and a line says so. Without network and without --inventory \
                    the lint is UNMEASURED. \
                    A file that a rule cannot read, such as a manifest of an unusual shape, is not a stop: it is an \
                    error finding of that rule at the file, and its message names the cause. \
                    In a fork, a line before the outcome measures the fork's own code: its declarations under \
                    `Sources` that are not a typealias, a re-export or a one-call forwarder, and their lines, as \
                    `rule codes fork own` counts them. It is a measure, not a finding, and changes no exit status. \
                    In a fork a finding is not counted when only the upstream's public API causes it: it sits on the \
                    parameters, types, generics, conformances or deprecated old name of a public declaration that the \
                    upstream has too at the baseline the inventory states, on a public import that the upstream's target \
                    has too, on any import of a Foundation module that the upstream's target has too, it is on the name of a \
                    file that the upstream has at the same path, on an existential parameter that the upstream declares with \
                    the same protocol, with or without `any`, on an override that only calls super and that the upstream \
                    declares, or on the spelling of `Void` or a shorthand type in the upstream's public declaration, it is a \
                    `Task.yield` in the body of a public function of that kind whose name says that it yields, or it is \
                    an empty target that the upstream has. There --fix takes no file of the upstream away and neither \
                    removes nor changes a public declaration of the upstream; a repair that would is not applied, and a line \
                    names it. \
                    Target growth is judged too, with --changed and without: the non-blank lines of Swift in each \
                    target under `Sources`, test support aside, against where the branch left origin/main. A target \
                    that grew by more than \(Growth.Allowance.push.lines) lines is an error in rule-works and in \
                    rule, and a note elsewhere, when a commit that grew it names no open issue as owner/name#number, \
                    or when the growth is not committed yet; an issue that cannot be read passes, and a line says so. \
                    For each function, initializer and computed property with a body of \(Rule::Rule.Compare.Declaration.body) lines \
                    or more that the working tree adds under Sources against where the branch left origin/main, the \
                    packages this package takes are asked, through census's public reading of declarations, for the words \
                    of its name; a name of one word is not asked about. A note "compare with" names at most \(Rule::Rule.Compare.Candidates.each) candidates of a \
                    declaration and \(Rule::Rule.Compare.Candidates.push) of a push and asks whether one call to one would \
                    leave nothing of the body. It is no finding and changes no exit status. When census does not answer, \
                    or holds an older interface of a package than the one taken, a line says so. \
                    \(Growth.Allowance.push.lines) lines because \(Growth.Allowance.push.reason). It does not see \
                    growth of \(Growth.Allowance.push.lines) lines or less at a time, misplaced code that takes the \
                    place of as much code, or growth in a new or renamed target.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Flag(
                    \.fix,
                    name: .long(.literal("fix")),
                    help: .init(abstract: "Rewrite what Source Repair can before reporting.")
                )
                Command::Command.Flag(
                    \.changed,
                    name: .long(.literal("changed")),
                    help: .init(
                        abstract: "Lint only the Swift files that differ from where the branch left origin/main (committed, "
                            + "staged, unstaged and new) and the manifests, with the facts of the whole package; --report measures all."
                    )
                )
                Command::Command.Option(
                    \.rule,
                    name: .long(.literal("rule")),
                    placeholder: "rules",
                    help: .init(abstract: "With --fix, run only the repairs of these rules, separated by commas.")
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
                    \.roles,
                    name: .long(.literal("roles")),
                    placeholder: "file",
                    help: .init(abstract: Rule::Rule.Roles.help)
                )
                Command::Command.Option(
                    \.class,
                    name: .long(.literal("class")),
                    placeholder: "class",
                    help: .init(abstract: "The class of a repository that is no library and that rule.codes' inventory does not hold.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                code = try await outcome()
            } catch {
                Console.Output.error("rule codes lint: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        static func standing(
            of repository: Swift.String,
            in inventory: Rule::Rule.Inventory,
            roles: Rule::Rule.Roles = .init(),
            stated: Swift.String
        ) -> (standing: Rule::Rule.Repository.Standing, line: Swift.String?) {
            let row = inventory[repository]
            let standing = Rule::Rule.Repository.Standing(row, stated: stated, roles: roles, in: inventory)
            if let row {
                guard row.kind == nil else { return (standing, nil) }
                return (
                    standing,
                    "rule codes lint: census has computed no class for \(repository), so the rules of a class did not run"
                )
            }
            guard stated.isEmpty else { return (standing, nil) }
            return (
                standing,
                "rule codes lint: \(repository) is not in rule.codes' public inventory, so it lints under the rule bundle "
                    + "and no rule of a library's class runs; a repository that is no library takes --class <class>, "
                    + "from the signed-in tool census_placement"
            )
        }

        static func refuse(library stated: Swift.String) throws(Rule::Rule.Error) {
            guard Rule::Rule.Kind.library(stated) else { return }
            throw .configuration(
                "--class \(stated) is a library's class, which census computes or states: it is never taken from the caller"
            )
        }

        private func outcome() async throws(Rule::Rule.Error) -> Swift.Int32 {
            do throws(Rule::Rule.Error) {
                let executable = try Rule::Rule.Source.Application.Executable.path()
                if let line = Self.stale(built: Rule.Application.Version.built, executable: executable, git: Git.Client()) { print(line) }
            } catch {}
            try Self.refuse(library: self.class)
            let selected = try Self.selection(rules: rules, kind: kind, fix: fix, report: report)
            let named = try Self.named(rule, fix: fix, rules: rules)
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
            let origin = try Rule::Rule.Repository.origin(remote)
            let messages = rules ? [] : Message.unpushed(at: root, git: git)
            var only: Swift.Set<Git.Path>?
            if changed {
                let comparison = try Comparison(at: root, git: git)
                if comparison.files.isEmpty {
                    for line in messages { print(line) }
                    print(comparison.empty(subject: "\(origin)@\(revision.prefix(12))", messages: messages.count))
                    return messages.isEmpty ? 0 : 1
                }
                only = Swift.Set(comparison.files.compactMap(Git.Path.init(rawValue:)))
            }
            let held = try await Rule::Rule.Inventory.obtain(inventory)
            let (repository, moved) = try Rule::Rule.Repository.present(origin, in: held)
            if let moved { print(moved) }
            let (inventoried, line) = Self.standing(
                of: "\(repository)",
                in: held,
                roles: try await Rule::Rule.Roles.obtain(roles),
                stated: self.class
            )
            if let line { print(line) }
            let (standing, upstream) = Rule.Application.Fork.standing(inventoried, of: held["\(repository)"])
            if let upstream { print(upstream) }
            let bundle = try Rule::Rule.Source.Application.bundle(
                Rule::Rule.Repository.Coordinate.bundle(kind: standing.kind)
            )
            let identity = "\(repository)@\(revision)"
            let tools = Rule::Rule.Source.Application.tools(
                cache: Environment.read("XDG_CACHE_HOME"),
                home: Environment.read("HOME")
            )
            let application = Rule::Rule.Source.Application(standing: standing)
            var subject = try Rule::Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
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
                do throws(Git.Client.Error) { paths = try git.paths(at: root) } catch {
                    throw .repository("cannot list the files of the Git checkout at \(root): \(error)")
                }
                let mended = try await application.mend(
                    subject: subject,
                    bundle: bundle,
                    paths: paths.compactMap(Git.Path.init(rawValue:)),
                    only: only,
                    rules: named,
                    preparation: preparation
                )
                lines += Self.lines(mended)
                only?.formUnion((mended.added + mended.moved.map(\.to)).compactMap(Git.Path.init(rawValue:)))
                let gone = mended.deleted + mended.moved.map(\.from)
                if !gone.isEmpty {
                    try await application.unlist(gone.compactMap(Git.Path.init(rawValue:)), root: "\(root)", git: git.executable)
                    lines.append(
                        "rule codes lint: the repair moved or removed \(gone.count) files and took their old paths out "
                            + "of Git's index; `git status` shows them"
                    )
                }
                if mended.changed {
                    subject = try Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
                    preparation = try await application.prepare(subject: subject, tools: tools, linter: linter)
                }
                let repaired = try await application.repair(
                    subject: subject,
                    bundle: bundle,
                    only: only,
                    preparation: preparation
                )
                lines += Self.lines(repaired)
                if repaired.changed {
                    subject = try Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
                    preparation = try await application.prepare(subject: subject, tools: tools, linter: linter)
                }
                if changed {
                    do throws(Git.Client.Error) {
                        lines += Comparison.pending(
                            try git.status(at: root),
                            before: statusEntries,
                            package: Self.folder(of: "\(root)", in: try git.top(at: root))
                        )
                    } catch {
                        throw .repository("cannot read the Git checkout at \(root) after the repair: \(error)")
                    }
                }
            }
            let measured = try await application.measure(
                subject: subject,
                bundle: bundle,
                only: report.isEmpty ? only : nil,
                preparation: preparation
            )
            let bytes = Swift.type(of: measured).serialize(measured).serialize(keys: true ? .sorted : .preserved)
            let parsed: Rule::Rule.Source.Report
            do throws(JSON.Error) {
                parsed = try .deserialize(JSON.parse(bytes))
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
                do throws(Either<Thread::Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                    try await file.write.atomic(bytes + "\n", on: .shared)
                } catch {
                    throw .filesystem("cannot write the report to \(report): \(error)")
                }
            }
            var overruns: [Swift.String] = []
            var unread = false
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
                let ratchet = await Self.ratchet { () async throws(Rule::Rule.Error) in
                    try await Rule::Rule.CI.Command.Source.Baseline.overruns(
                        repository: repository,
                        revision: revision,
                        head: "\(root)",
                        counts: counts,
                        bundle: bundle,
                        measurer: measurer,
                        xcodeApplication: nil,
                        tools: tools,
                        linter: linter,
                        standing: standing
                    )
                }
                overruns = ratchet.failing
                lines += ratchet.notes
                unread = ratchet.unread
            }
            let growth = await Growth.measure(at: root, of: repository, git: git)
            lines += growth.notes
            unread = unread || growth.unread
            let lower = await Lower.measure(at: root, git: git)
            lines += lower.said
            let faults = messages + growth.failing
            let code = Self.code(
                Rule::Rule.CI.Command.Source.Policy.strict.code(
                    status: Rule::Rule.Source.Report.Status(parsed, expected: parsed.commitment),
                    errors: Self.errors(in: parsed, root: "\(root)", only: only) || !overruns.isEmpty || !faults.isEmpty
                ),
                unread: unread
            )
            var outcome = Self.lines(
                parsed,
                root: "\(root)",
                only: only,
                overruns: overruns,
                messages: faults,
                compared: lower.notes,
                subject: "\(repository)@\(revision.prefix(12))" + (uncommitted || fix ? ", working tree" : "")
                    + (changed ? ", changed files" : ""),
                exitCode: code
            )
            if standing.fork {
                outcome.insert(Self.own(of: "\(root)", subject: "\(repository)@\(revision.prefix(12))"), at: outcome.indices.last ?? outcome.endIndex)
            }
            lines += outcome
            for line in lines { print(line) }
            return code
        }

        static func ratchet(
            _ compare: () async throws(Rule::Rule.Error) -> (failing: [Swift.String], notes: [Swift.String])
        ) async -> (failing: [Swift.String], notes: [Swift.String], unread: Swift.Bool) {
            do throws(Rule::Rule.Error) {
                let compared = try await compare()
                return (compared.failing, compared.notes, false)
            } catch {
                guard case .unmeasured = error else { return ([], ["ratchet: nothing was compared: \(error)"], false) }
                return ([], ["ratchet: the baseline could not be read, so nothing was compared: \(error)"], true)
            }
        }

        static func code(_ code: Swift.Int32, unread: Swift.Bool) -> Swift.Int32 {
            unread ? Rule::Rule.Source.Report.Status.unmeasured.code : code
        }

        static func own(of root: Swift.String, subject: Swift.String) -> Swift.String {
            do throws(Rule::Rule.Error) {
                let own = Rule::Rule.Fork.Own(files: try Rule.Application.Fork.Own.sources(of: root))
                return own.measure(of: subject)
            } catch {
                return "rule codes lint: \(subject): measure: the fork's own code was not measured: \(error)"
            }
        }

        static func changed(
            _ entries: [Swift.String],
            among paths: [Swift.String],
            package: Swift.String = ""
        ) -> [Swift.String] {
            if entries.contains(where: { $0.hasSuffix("/") && package.hasPrefix($0) }) {
                return paths.filter { $0.hasSuffix(".swift") }
            }
            let local = entries.compactMap { entry in
                entry.hasPrefix(package) ? Swift.String(entry.dropFirst(package.count)) : nil
            }
            let files = Swift.Set(local.filter { !$0.hasSuffix("/") })
            let directories = Swift.Set(local.filter { $0.hasSuffix("/") })
            return paths.filter { path in
                path.hasSuffix(".swift")
                    && (files.contains(path)
                        || path.indices.contains { path[$0] == "/" && directories.contains(Swift.String(path[...$0])) })
            }
        }

        static func folder(of root: Swift.String, in top: Swift.String) -> Swift.String {
            let base = top.hasSuffix("/") ? top : top + "/"
            guard root.hasPrefix(base) else { return "" }
            let folder = root.dropFirst(base.count)
            guard !folder.isEmpty else { return "" }
            return folder.hasSuffix("/") ? Swift.String(folder) : folder + "/"
        }

        static func errors(
            in report: Rule::Rule.Source.Report,
            root: Swift.String,
            only: Swift.Set<Git.Path>?
        ) -> Swift.Bool {
            guard let only else { return report.errors }
            let prefix = root.hasSuffix("/") ? root : root + "/"
            return report.measurements.contains { measurement in
                guard case .findings(let findings) = measurement.verdict else { return false }
                return findings.contains { finding in
                    let file = finding.diagnostic.location.file.path?.string ?? finding.diagnostic.location.file.id
                    return finding.diagnostic.severity == .error
                        && Git.Path(rawValue: file.hasPrefix(prefix) ? Swift.String(file.dropFirst(prefix.count)) : file)
                            .map(only.contains) ?? false
                }
            }
                || report.artifacts.contains { evidence in
                    if case .findings = evidence.verdict { only.contains(evidence.artifact.path) } else { false }
                }
                || report.controls.contains { evidence in
                    if case .findings = evidence.verdict { true } else { false }
                }
        }

        static func named(
            _ rule: Swift.String,
            fix: Swift.Bool,
            rules: Swift.Bool
        ) throws(Rule::Rule.Error) -> Swift.Set<Swift.String> {
            guard !rule.isEmpty else { return [] }
            guard fix, !rules else { throw .configuration("--rule goes with --fix") }
            return Swift.Set(
                rule.split(separator: ",").map { name in
                    Swift.String(name.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed())
                }
            )
        }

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

        static func lines(_ repaired: Rule.Source.Repaired) -> [Swift.String] {
            let named = Swift.Set(repaired.repairs.map(\.file.description))
            var lines: [Swift.String] = repaired.repairs.map { repair in
                repair.lines.isEmpty
                    ? "fixed: \(repair.file): \(repair.rule): lines added, none changed"
                    : "fixed: \(repair.file): \(repair.rule): lines \(repair.spans) changed or removed"
            }
            lines += repaired.rewritten.filter { !named.contains($0) }.map { "fixed: \($0)" }
            lines += repaired.added.map { "fixed: \($0) (new file)" }
            lines += repaired.moved.map { "fixed: \($0.from) -> \($0.to)" }
            lines += repaired.deleted.map { "fixed: \($0) (removed, its text is in another file)" }
            lines += repaired.declined.map { "not fixed: \($0.file): \($0.reason)" }
            return lines
        }

        static func lines(
            _ report: Rule::Rule.Source.Report,
            root: Swift.String,
            only: Swift.Set<Git.Path>? = nil,
            overruns: [Swift.String],
            messages: [Swift.String] = [],
            compared: [Swift.String] = [],
            subject: Swift.String,
            exitCode: Swift.Int32
        ) -> [Swift.String] {
            let status = Rule::Rule.Source.Report.Status(report, expected: report.commitment)
            if case .unmeasured = status {
                return messages
                    + Rule::Rule.CI.Command.Source.summary(report, exitCode: exitCode, limit: .max)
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
                    let file = relative(diagnostic.location.file.path?.string ?? diagnostic.location.file.id)
                    guard only.map({ only in Git.Path(rawValue: file).map(only.contains) ?? false }) ?? true else { continue }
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
            for evidence in report.artifacts {
                guard case .findings(let reasons) = evidence.verdict else { continue }
                guard only?.contains(evidence.artifact.path) ?? true else { continue }
                counts.errors += reasons.count
                lines += reasons.map { "\(evidence.artifact.path): error: [\(evidence.predicate.token)] \($0.code): \($0.detail)" }
            }
            for evidence in report.controls {
                guard case .findings(let reasons) = evidence.verdict else { continue }
                counts.errors += reasons.count
                lines += reasons.map { "control \(evidence.identity): error: \($0.code): \($0.detail)" }
            }
            counts.errors += messages.count
            lines += messages
            counts.notes += compared.count
            lines += compared
            lines += overruns
            let total = counts.errors + counts.warnings + counts.notes
            let outcome =
                switch exitCode {
                case 0: "Quality · source would pass"
                case Rule::Rule.Source.Report.Status.unmeasured.code: "UNMEASURED: Quality · source could not be measured"
                default: "Quality · source would fail"
                }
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

    extension Rule.Application.Lint {
        static func stale(built: Swift.String, executable: File.Path, git: Git.Client) -> Swift.String? {
            guard let commit = Git.Object.ID(rawValue: built) else { return nil }
            let text = "\(executable)"
            guard let slash = text.lastIndex(of: "/") else { return nil }
            let directory: File.Path
            do throws(Path::Path.Error) {
                directory = try File.Path(slash == text.startIndex ? "/" : Swift.String(text[..<slash]))
            } catch {
                return nil
            }
            do throws(Git.Client.Error) {
                guard try git.repository(at: directory), try git.contains(commit: commit, at: directory) else { return nil }
                let head = try git.head("refs/remotes/origin/main", at: directory)
                guard head != commit, try git.ancestor(commit, of: head, at: directory) else { return nil }
                let behind = try git.count(of: "\(commit)..\(head)", at: directory)
                let checkout = try git.top(at: directory)
                let commits = "\(behind)" == "1" ? "1 commit" : "\(behind) commits"
                return "rule codes lint: this rule was built from \("\(commit)".prefix(12)), \(commits) "
                    + "behind origin/main \("\(head)".prefix(12)) of its checkout \(checkout); rebuild it there"
            } catch {
                return nil
            }
        }
    }
#endif
