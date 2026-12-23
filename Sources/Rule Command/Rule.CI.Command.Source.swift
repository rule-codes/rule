#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Source
    import Rule_Source_Policy
    import Rule_Source_Workspace
    import Source_Report

    extension Rule.CI.Command {
        package struct Source: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String
            package var revision: Swift.String
            package var root: Swift.String
            package var xcodeApplication: Swift.String
            package var jobs: Swift.Int?
            package var exitPolicy: Swift.String
            package var inventory: Swift.String
            package var roles: Swift.String

            package init(
                repository: Swift.String = "",
                revision: Swift.String = "",
                root: Swift.String = "",
                xcodeApplication: Swift.String = "",
                jobs: Swift.Int? = nil,
                exitPolicy: Swift.String = Policy.strict.rawValue,
                inventory: Swift.String = "",
                roles: Swift.String = ""
            ) {
                self.inventory = inventory
                self.roles = roles
                self.repository = repository
                self.revision = revision
                self.root = root
                self.xcodeApplication = xcodeApplication
                self.jobs = jobs
                self.exitPolicy = exitPolicy
            }
        }

        static func source(_ arguments: [Swift.String]) async {
            var command: Source
            do throws(Command::Command.Error) {
                command = try Command::Command.parse(
                    Source.self,
                    from: arguments,
                    initial: .init()
                )
            } catch {
                if case .helpRequested = error {
                    print(Source.usage)
                    terminate(0)
                }
                Console.Output.error("rule codes ci source: \(error)\n")
                terminate(64)
            }
            do throws(Rule.Error) {
                try await command.run()
            } catch {
                Console.Output.error("rule codes ci source: \(error)\n")
                terminate(2)
            }
        }
    }

    extension Rule.CI.Command.Source {
        static func refusal(
            xcodeApplication: Swift.String,
            on platform: Rule.Source.Policy.Platform?
        ) -> Swift.String? {
            guard !xcodeApplication.isEmpty else { return nil }
            guard platform == .macOSARM64 else {
                return "--xcode-application is accepted on macOS only"
            }
            guard xcodeApplication.hasPrefix("/Applications/"), xcodeApplication.hasSuffix(".app") else {
                return "--xcode-application must name an application under /Applications"
            }
            return nil
        }

        static func summary(
            _ report: Rule::Rule.Source.Report,
            exitCode: Swift::Int32,
            limit: Swift::Int = 50
        ) -> [Swift::String] {
            var lines: [Swift::String] = []
            switch Rule::Rule.Source.Report.Status(report, expected: report.commitment) {
            case .clean:
                lines.append("rule codes ci source: clean (exit \(exitCode))")

            case .findings:
                lines.append("rule codes ci source: findings (exit \(exitCode))")

            case .unmeasured:
                lines.append("rule codes ci source: UNMEASURED, the report is incomplete (exit \(exitCode))")
                do throws(Rule::Rule.Source.Report.Complete.Error) {
                    _ = try Rule::Rule.Source.Report.Complete(report, expected: report.commitment)
                } catch {
                    lines.append("unmeasured: incomplete report: \(error)")
                }
                for measurement in report.measurements {
                    guard case .unmeasured(let reasons) = measurement.verdict else { continue }
                    var named: Swift::Set<Rule::Rule.Source.Reason> = []
                    for observation in measurement.observations {
                        guard case .unmeasured(let reason) = observation.coverage else { continue }
                        named.insert(reason)
                        let line =
                            "unmeasured: \(observation.file): \(observation.rule.token): \(reason.code): \(reason.detail)"
                        if !lines.contains(line) { lines.append(line) }
                    }
                    for reason in reasons where !named.contains(reason) {
                        lines.append("unmeasured: \(measurement.engine.token): \(reason.code): \(reason.detail)")
                    }
                }
                for evidence in report.artifacts {
                    guard case .unmeasured(let reasons) = evidence.verdict else { continue }
                    for reason in reasons {
                        lines.append("unmeasured: \(evidence.artifact.path): \(reason.code): \(reason.detail)")
                    }
                }
                for evidence in report.controls {
                    guard case .unmeasured(let reasons) = evidence.verdict else { continue }
                    for reason in reasons {
                        lines.append("unmeasured: control \(evidence.identity): \(reason.code): \(reason.detail)")
                    }
                }
            }

            var findings: [Swift::String] = []
            for measurement in report.measurements {
                guard case .findings(let found) = measurement.verdict else { continue }
                for finding in found {
                    let diagnostic = finding.diagnostic
                    let location = diagnostic.location
                    findings.append(
                        "\(location.file.path?.string ?? location.file.id):\(location.line):\(location.column): "
                            + "\(diagnostic.severity): [\(measurement.engine.token) \(finding.rule.token)] "
                            + diagnostic.message
                    )
                }
            }
            for evidence in report.artifacts {
                guard case .findings(let reasons) = evidence.verdict else { continue }
                for reason in reasons {
                    findings.append(
                        "\(evidence.artifact.path): [\(evidence.predicate.token)] \(reason.code): \(reason.detail)"
                    )
                }
            }
            for evidence in report.controls {
                guard case .findings(let reasons) = evidence.verdict else { continue }
                for reason in reasons {
                    findings.append("control \(evidence.identity): \(reason.code): \(reason.detail)")
                }
            }

            lines.append(contentsOf: findings.prefix(limit))
            if findings.count > limit {
                lines.append(
                    "\(findings.count - limit) more findings omitted; the JSON report on standard output has all \(findings.count)"
                )
            }
            return lines
        }
    }

    extension Rule.CI.Command.Source {

        package static var configuration: Command::Command.Configuration {
            .init(name: "source", abstract: "Measure one checked-out package source subject.")
        }

        static let usage = """
            Measure one checked-out package:

              rule codes ci -- source --repository <owner/name> --revision <commit>
                --root <package-root>
                [--xcode-application </Applications/Xcode.app>]
                [--jobs <positive-count>] [--exit-policy <advisory|strict>]
                [--inventory <file>] [--roles <file>]

            --revision is an exact lowercase 40-character commit and --root an
            absolute path. --exit-policy defaults to strict, the policy Rule.CI's
            Quality · source job runs with, so the exit code is Rule.CI's verdict.
            swift-format and SwiftLint are the ones the source policy pins for
            this platform, each checked against its digest; the linter runner
            is this rule executable, built from source with the rules it bakes. On macOS swift-format is copied
            out of the pinned Xcode; --xcode-application, accepted on macOS
            only, names another application under /Applications that carries
            the same pinned Xcode. On Linux swift-format is the one of the
            pinned Swift toolchain, found on PATH.
            The lint bundle follows the repository's class, and the licence rules
            whether it is public, both as its row in rule.codes' inventory states
            them: fetched from rule.codes, or read from --inventory. A repository
            the inventory does not hold is not public and gets the rule bundle.
            A platform package, as the inventory states, and the holder of the
            role kernel, as census's roles state (fetched from rule.codes, or read
            from --roles), may name a platform namespace.

            The JSON report goes to standard output. A bounded summary goes to
            standard error: the outcome, every reason a report is unmeasured, and
            each finding as location, severity, rule and message.

            Once the report is produced, the exit policy decides the status:
              advisory  0 when the report is complete, with or without findings.
              strict    0 when the report is complete with no error-severity
                        finding, no artifact or control finding, and no rule
                        with more findings than at the baseline commit; 1
                        otherwise. The baseline is the first parent of
                        --revision; it is read through `gh`.
              both      2 when the report is incomplete (unmeasured).
            Invalid arguments exit 64 before measurement; other failures exit 2.
            """

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name"
                )
                Command::Command.Option(
                    \.revision,
                    name: .long(.literal("revision")),
                    placeholder: "commit"
                )
                Command::Command.Option(
                    \.root,
                    name: .long(.literal("root")),
                    placeholder: "package-root"
                )
                Command::Command.Option(
                    \.xcodeApplication,
                    name: .long(.literal("xcode-application")),
                    placeholder: "/Applications/Xcode.app"
                )
                Command::Command.Option(
                    \.jobs,
                    name: .long(.literal("jobs")),
                    placeholder: "positive-count"
                )
                Command::Command.Option(
                    \.exitPolicy,
                    name: .long(.literal("exit-policy")),
                    placeholder: "advisory|strict"
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "file"
                )
                Command::Command.Option(
                    \.roles,
                    name: .long(.literal("roles")),
                    placeholder: "file"
                )
            }
        }

        package mutating func validate() throws(Command::Command.Error) {
            guard Rule::Rule.Repository.Slug(repository) != nil else {
                throw .validationFailed(reason: "--repository must be owner/name")
            }
            guard revision.utf8.count == 40,
                revision.utf8.allSatisfy({
                    ($0 >= 48 && $0 <= 57) || ($0 >= 97 && $0 <= 102)
                })
            else {
                throw .validationFailed(
                    reason: "--revision must be an exact lowercase 40-character commit"
                )
            }
            guard root.hasPrefix("/") else {
                throw .validationFailed(reason: "--root must be an absolute package path")
            }
            if let reason = Self.refusal(xcodeApplication: xcodeApplication, on: .host) {
                throw .validationFailed(reason: reason)
            }
            guard jobs.map({ $0 > 0 }) ?? true else {
                throw .validationFailed(reason: "--jobs must be positive")
            }
            guard Policy(rawValue: exitPolicy) != nil else {
                throw .validationFailed(reason: "--exit-policy must be advisory or strict")
            }
        }

        package mutating func run() async throws(Rule.Error) {
            guard let slug = Rule::Rule.Repository.Slug(self.repository) else {
                throw .configuration("--repository must be owner/name")
            }
            let held = try await Rule.Inventory.obtain(inventory)
            let row = held["\(slug)"]
            let (standing, line) = Rule.Application.Fork.standing(
                Rule.Repository.Standing(row, roles: try await Rule.Roles.obtain(roles), in: held),
                of: row
            )
            if let line { Console.Output.error(line + "\n") }
            if let defaults = standing.defaults {
                Console.Output.error(
                    "rule codes lint: upstream default traits read: \(defaults.sorted().joined(separator: ", "))\n"
                )
            }
            let bundle = try Rule.Source.Application.bundle(
                Rule.Repository.Coordinate.bundle(kind: standing.kind)
            )
            let subject = try Rule.Source.Workspace.subject(
                repository: slug,
                revision: revision,
                root: root
            )
            let application = Rule.Source.Application(standing: standing)
            let linter = try Rule.Source.Application.Executable.running()
            let local = try Rule.Source.Application.directory(artifactsIn: root)[
                directory: File.Path.Component(unchecked: "tools")
            ]
            let tools =
                Rule.Source.Application.tools(
                    cache: Environment.read("XDG_CACHE_HOME"),
                    home: Environment.read("HOME")
                ) ?? local
            let preparation = try await application.prepare(
                subject: subject,
                xcodeApplication: xcodeApplication.isEmpty ? nil : xcodeApplication,
                tools: tools,
                linter: linter
            )
            let measured = try await application.measure(
                subject: subject,
                bundle: bundle,
                jobs: jobs,
                preparation: preparation
            )
            let bytes = Swift.type(of: measured).serialize(measured).serialize(keys: true ? .sorted : .preserved)
            let report: Rule::Rule.Source.Report
            do throws(JSON.Error) {
                report = try .deserialize(JSON.parse(bytes))
            } catch {
                throw .configuration("source report serialization did not parse: \(error)")
            }
            let status = Rule::Rule.Source.Report.Status(report, expected: report.commitment)
            var ratchet: (failing: [Swift.String], notes: [Swift.String]) = ([], [])
            if status != .unmeasured {
                let measurer = Rule.Source.Application.measurer(of: preparation, bundle: bundle)
                let counts = Ratchet.counts(report)
                Record.keep(counts, of: slug, at: revision, measurer: measurer, in: tools)
                ratchet = try await Baseline.overruns(
                    repository: slug,
                    revision: revision,
                    head: root,
                    counts: counts,
                    bundle: bundle,
                    measurer: measurer,
                    xcodeApplication: xcodeApplication.isEmpty ? nil : xcodeApplication,
                    tools: tools,
                    linter: linter,
                    standing: standing
                )
            }
            let code = (Policy(rawValue: exitPolicy) ?? .strict).code(
                status: status,
                errors: report.errors || !ratchet.failing.isEmpty
            )
            print(bytes)
            for line in Self.summary(report, exitCode: code) + ratchet.failing + ratchet.notes {
                Console.Output.error(line + "\n")
            }
            Process.Exit.normal(code)
        }
    }
#endif
