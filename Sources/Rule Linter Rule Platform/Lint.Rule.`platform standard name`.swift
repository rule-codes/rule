public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `platform standard name` = Lint.Rule.`platform standard name`(in: nil, standing: .init())

    public static func `platform standard name`(
        in repository: Rule::Rule.Repository.Coordinate?,
        standing: Rule::Rule.Repository.Standing
    ) -> Lint.Rule {
        let standard = standing.layer == .standard
        var shims: Swift::Set<Swift::String> = ["swift_"]
        if let repository {
            shims.insert(Swift::String(repository.name.lowercased().filter { $0.isLetter || $0.isNumber }) + "_")
        }
        return Lint.Rule(
            id: "platform standard name",
            default: .warning,
            controls: standard ? platformStandardNameControls : platformStandardNameOutsideControls,
            observe: { [shims] source, severity in
                guard standard, platformIsLibrarySource(source.path.underlying) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let visitor = PlatformStandardNameVisitor(shims: shims)
                visitor.walk(source.tree)
                return Lint.Rule.Observation(
                    findings: visitor.found.map { found in
                        Lint.Scope.record(
                            at: found.node,
                            in: source,
                            severity: severity,
                            identifier: "platform standard name",
                            message: "[platform standard name]: the standard's package calls only what POSIX.1-2024 "
                                + "defines. `\(found.name)` is no name of it; move the code that needs it to the "
                                + "package of the system that has it, or, where it spells a feature the standard "
                                + "defines, name the standard on the declaration: `// SOURCE: <document>, <section>`."
                        )
                    },
                    coverage: .measured
                )
            }
        )
    }
}

private let platformStandardNameControls: [Lint.Rule.Control] = [
    .init(
        id: "platform standard name in a body",
        source: "func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }",
        path: "Sources/ISO 9945 Kernel Clock/Clock.swift",
        expectation: .findings(2)
    ),
    .init(
        id: "platform standard name of the standard",
        source: "func now() { var time = timespec(); clock_gettime(CLOCK_MONOTONIC, &time); _ = O_CLOEXEC }",
        path: "Sources/ISO 9945 Kernel Clock/Clock.swift",
        expectation: .clean
    ),
    .init(
        id: "platform standard name of the package's own shim",
        source: "func spawn() { swift_posix_spawn(); iso9945_pipe_close_on_exec() }",
        path: "Sources/ISO 9945 Kernel Process/Spawn.swift",
        expectation: .clean
    ),
    .init(
        id: "platform standard name with its source",
        source: "// SOURCE: POSIX.1-2024, sys/stat.h, st_mtim\nfunc modified(_ s: stat) -> timespec { s.st_mtimespec }",
        path: "Sources/ISO 9945 Kernel File/Stats.swift",
        expectation: .clean
    ),
    .init(
        id: "platform standard name of a module",
        source: "let kernel = ISO_9945::ISO.self",
        path: "Sources/ISO 9945 Kernel/Kernel.swift",
        expectation: .clean
    ),
]

private let platformStandardNameOutsideControls: [Lint.Rule.Control] = [
    .init(
        id: "platform standard name in a package of one system",
        source: "func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }",
        path: "Sources/Darwin Kernel Clock/Clock.swift",
        expectation: .clean,
        applicability: .inapplicable
    )
]
