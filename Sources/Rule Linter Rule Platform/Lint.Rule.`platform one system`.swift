public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `platform one system` = Lint.Rule.`platform one system`(in: .init())

    public static func `platform one system`(in standing: Rule::Rule.Repository.Standing) -> Lint.Rule {
        let standard = standing.layer == .standard
        return Lint.Rule(
            id: "platform one system",
            default: .warning,
            controls: standard ? platformOneSystemControls : platformOneSystemOutsideControls,
            observe: { source, severity in
                guard standard, platformIsLibrarySource(source.path.underlying) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let visitor = PlatformOneSystemVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return Lint.Rule.Observation(
                    findings: visitor.found.map { found in
                        Lint.Scope.record(
                            at: found.node,
                            in: source,
                            severity: severity,
                            identifier: "platform one system",
                            message: "[platform one system]: the standard's package offers what every system "
                                + "offers. `\(found.name)` exists only under `\(found.condition)`; move it to the "
                                + "package of that system, or, where the standard defines it and one system lacks it, "
                                + "name the standard on it: `// SOURCE: <document>, <section>`."
                        )
                    },
                    coverage: .measured
                )
            }
        )
    }
}

private let platformOneSystemControls: [Lint.Rule.Control] = [
    .init(
        id: "platform one system public member for one system",
        source: "extension Flush {\n#if canImport(Darwin)\npublic static func fullFsync(fd: Int32) {}\n#endif\n}",
        path: "Sources/ISO 9945 Kernel File/Flush.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "platform one system public extension for one system",
        source: "#if canImport(Glibc) || canImport(Musl)\nextension Advice {\npublic static var hugePage: Self { .init() }\n}\n#endif",
        path: "Sources/ISO 9945 Kernel Memory/Advice.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "platform one system selection of the C library",
        source: "#if canImport(Darwin)\npublic func size() -> Int { 1 }\n#elseif canImport(Glibc)\npublic func size() -> Int { 2 }\n#endif",
        path: "Sources/ISO 9945 Kernel/Size.swift",
        expectation: .clean
    ),
    .init(
        id: "platform one system with its source",
        source: "#if os(Linux)\n// SOURCE: POSIX.1-2024, send, MSG_NOSIGNAL\npublic static let noSignal = 1\n#endif",
        path: "Sources/ISO 9945 Kernel Socket/Flags.swift",
        expectation: .clean
    ),
    .init(
        id: "platform one system internal declaration",
        source: "#if os(macOS)\nfunc clone() {}\n#endif",
        path: "Sources/ISO 9945 Kernel File/Clone.swift",
        expectation: .clean
    ),
    .init(
        id: "platform one system every system but one",
        source: "#if !os(Windows)\npublic func fork() {}\n#endif",
        path: "Sources/ISO 9945 Kernel Process/Fork.swift",
        expectation: .clean
    ),
]

private let platformOneSystemOutsideControls: [Lint.Rule.Control] = [
    .init(
        id: "platform one system in a package of one system",
        source: "#if canImport(Darwin)\npublic func fullFsync() {}\n#endif",
        path: "Sources/Darwin Kernel File/Flush.swift",
        expectation: .clean,
        applicability: .inapplicable
    )
]

internal func platformIsLibrarySource(_ path: Swift::String) -> Swift::Bool {
    let components = path.split(separator: "/", omittingEmptySubsequences: true)
    guard let name = components.last else { return false }
    if name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift")) { return false }
    return !components.contains { $0 == "Tests" || $0 == "Experiments" || $0 == "Examples" || $0.hasPrefix(".") }
}
