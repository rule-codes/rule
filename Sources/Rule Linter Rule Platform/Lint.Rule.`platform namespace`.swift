public import Lint
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `platform namespace` = Lint.Rule.`platform namespace`(in: .init())

    public static func `platform namespace`(in standing: Rule::Rule.Repository.Standing) -> Lint.Rule {
        let platform = standing.platform || standing.layer != nil
        return Lint.Rule(
            id: "platform namespace",
            default: .error,
            controls: platform ? platformNamespacePlatformControls : platformNamespaceControls,
            observe: { source, severity in
                guard !platform, !platformNamespaceIsPackageManifest(source.file.name.path) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let visitor = PlatformNamespaceVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter
                )
                visitor.walk(source.tree)
                return Lint.Rule.Observation(findings: visitor.matches, coverage: .measured)
            }
        )
    }
}

private let platformNamespaceControls: [Lint.Rule.Control] = [
    .init(
        id: "platform namespace in a user above kernel",
        source: "let size: POSIX.Kernel.File.Size = 0",
        path: "Sources/Motion Take File/Motion.Take.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "platform namespace inside an os condition",
        source: "#if os(Linux)\nlet affinity = Linux.Kernel.Thread.Affinity.self\n#endif",
        path: "Sources/Thread/Thread.Executor.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "platform namespace in a call",
        source: "func exit() { Windows.Kernel.Process.Exit.now(0) }",
        path: "Sources/Process/Process.Exit.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "platform namespace module qualified kernel",
        source: "let size: Kernel::Kernel.File.Size = 0",
        path: "Sources/Motion Take File/Motion.Take.swift",
        expectation: .clean
    ),
    .init(
        id: "platform namespace kernel",
        source: "let size: Kernel.File.Size = 0",
        path: "Sources/Motion Take File/Motion.Take.swift",
        expectation: .clean
    ),
]

private let platformNamespacePlatformControls: [Lint.Rule.Control] = [
    .init(
        id: "platform namespace in a platform package",
        source: "extension POSIX.Kernel.IO.Read {}",
        path: "Sources/POSIX Kernel/POSIX.Kernel.IO.Read.swift",
        expectation: .clean,
        applicability: .inapplicable
    ),
    .init(
        id: "platform namespace in the holder of the role kernel",
        source: "#if os(Linux)\npublic typealias Thread = Linux.Kernel.Thread\n#endif",
        path: "Sources/Kernel Thread/Kernel.Thread.swift",
        expectation: .clean,
        applicability: .inapplicable
    ),
]

internal let platformNamespaceRoots: Swift::Set<Swift::String> = ["POSIX", "Windows", "Darwin", "Linux"]

private func platformNamespaceIsPackageManifest(_ path: Swift::String) -> Swift::Bool {
    guard let name = path.split(separator: "/").last else { return false }
    return name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift"))
}
