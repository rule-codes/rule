public import Command
import Console
import Environment
import File_System
import GitHub
public import Rule_CI_Model
public import Rule_Model
import Rule_Repository_Policy
import Rule_Source
import Rule_Source_Policy
import Rule_Source_Workspace
import JSON
import Process
import Source_Report

extension Rule.CI.Command {
    public struct Source: Sendable, Command::Command.`Protocol` {
        public var repository: Swift.String
        public var revision: Swift.String
        public var root: Swift.String
        public var xcodeApplication: Swift.String
        public var jobs: Swift.Int?
        public var exitPolicy: Swift.String

        public init(
            repository: Swift.String = "",
            revision: Swift.String = "",
            root: Swift.String = "",
            xcodeApplication: Swift.String = "",
            jobs: Swift.Int? = nil,
            exitPolicy: Swift.String = Policy.strict.rawValue
        ) {
            self.repository = repository
            self.revision = revision
            self.root = root
            self.xcodeApplication = xcodeApplication
            self.jobs = jobs
            self.exitPolicy = exitPolicy
        }

        public static var configuration: Command::Command.Configuration {
            .init(name: "source", abstract: "Measure one checked-out package source subject.")
        }

        static let usage = """
            Measure one checked-out package:

              rule codes ci -- source --repository <owner/name> --revision <commit>
                --root <package-root>
                [--xcode-application </Applications/Xcode.app>]
                [--jobs <positive-count>] [--exit-policy <advisory|strict>]

            --revision is an exact lowercase 40-character commit and --root an
            absolute path. --exit-policy defaults to strict, the policy CI's
            Quality · source job runs with, so the exit code is CI's verdict.
            swift-format and SwiftLint are the ones the source policy pins for
            this platform, each checked against its digest; the linter runner
            is this rule executable, built from source with the rules it bakes. On macOS swift-format is copied
            out of the pinned Xcode; --xcode-application, accepted on macOS
            only, names another application under /Applications that carries
            the same pinned Xcode. On Linux swift-format is the one of the
            pinned Swift toolchain, found on PATH.
            The lint bundle follows the repository's organization; a repository
            outside rule.codes' organizations gets the rule bundle.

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

        public static var schema: Command::Command.Schema.Definition<Self> {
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
            }
        }

        public mutating func validate() throws(Command::Command.Error) {
            guard GitHub::GitHub.Repository.Slug(repository) != nil else {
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

        public mutating func run() async throws(Rule.Error) {
            guard let slug = GitHub::GitHub.Repository.Slug(self.repository) else {
                throw .configuration("--repository must be owner/name")
            }
            let deviation = Rule.Repository.Policy.Deviation.read(root: root)
            let stated = Rule.Layer(name: deviation.layer)
            let bundle = try Rule.Source.Application.bundle(
                Rule.Repository.Coordinate.bundle(of: slug, layer: stated, kind: deviation.kind)
            )
            let subject = try Rule.Source.Workspace.subject(
                repository: slug,
                revision: revision,
                root: root
            )
            let application = Rule.Source.Application()
            let linter = try Rule.Source.Application.Executable.running()
            // The tools are kept in one directory for every package this
            // machine lints, as `rule codes lint` keeps them, and the
            // package's own `.source/tools` only when there is no home.
            let local = try Rule.Source.Application.artifactDirectory(packageRoot: root)[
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
            let bytes = measured.json.serialize(keys: true ? .sorted : .preserved)
            let report: Source_Report::Source.Report
            do throws(JSON.Error) {
                report = try .init(jsonString: bytes)
            } catch {
                throw .configuration("source report serialization did not parse: \(error)")
            }
            let status = Source_Report::Source.Report.Status(report, expected: report.commitment)
            var ratchet: (failing: [Swift.String], notes: [Swift.String]) = ([], [])
            if status != .unmeasured {
                let measurer = Rule.Source.Application.measurer(of: preparation, bundle: bundle)
                let counts = Ratchet.counts(report)
                // The subject is the commit as Git has it, so its counts serve
                // the next commit, whose baseline it is.
                Record.keep(counts, of: slug, at: revision, measurer: measurer, in: tools)
                ratchet = try await Baseline.overruns(
                    repository: slug,
                    revision: revision,
                    counts: counts,
                    bundle: bundle,
                    measurer: measurer,
                    xcodeApplication: xcodeApplication.isEmpty ? nil : xcodeApplication,
                    tools: tools,
                    linter: linter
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
    /// Why `--xcode-application` cannot be taken on `platform`, or `nil`
    /// when it can. Omitted, it is accepted everywhere; given, it must be
    /// an application under /Applications, and the platform must be macOS.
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
        _ report: Source_Report::Source.Report,
        exitCode: Swift::Int32,
        limit: Swift::Int = 50
    ) -> [Swift::String] {
        var lines: [Swift::String] = []
        switch Source_Report::Source.Report.Status(report, expected: report.commitment) {
        case .clean:
            lines.append("rule codes ci source: clean (exit \(exitCode))")

        case .findings:
            lines.append("rule codes ci source: findings (exit \(exitCode))")

        case .unmeasured:
            lines.append("rule codes ci source: UNMEASURED, the report is incomplete (exit \(exitCode))")
            do throws(Source_Report::Source.Report.Complete.Error) {
                _ = try Source_Report::Source.Report.Complete(report, expected: report.commitment)
            } catch {
                lines.append("unmeasured: incomplete report: \(error)")
            }
            for measurement in report.measurements {
                guard case .unmeasured(let reasons) = measurement.verdict else { continue }
                for reason in reasons {
                    lines.append("unmeasured: \(measurement.engine.token): \(reason.code): \(reason.detail)")
                }
            }
            for evidence in report.artifactEvidence {
                guard case .unmeasured(let reasons) = evidence.verdict else { continue }
                for reason in reasons {
                    lines.append("unmeasured: \(evidence.artifact.path): \(reason.code): \(reason.detail)")
                }
            }
            for evidence in report.controlEvidence {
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
                    "\(location.file.path ?? location.file.id):\(location.line):\(location.column): "
                        + "\(diagnostic.severity): [\(measurement.engine.token) \(finding.rule.token)] "
                        + diagnostic.message
                )
            }
        }
        for evidence in report.artifactEvidence {
            guard case .findings(let reasons) = evidence.verdict else { continue }
            for reason in reasons {
                findings.append(
                    "\(evidence.artifact.path): [\(evidence.predicate.token)] \(reason.code): \(reason.detail)"
                )
            }
        }
        for evidence in report.controlEvidence {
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
