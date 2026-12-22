public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `test run trait` = Lint.Rule(
        id: "test run trait",
        default: .note,
        controls: [
            .init(
                id: "test run trait time limit and serialized",
                source: "@Suite(.serialized) struct `Stack Tests` { @Test(.timeLimit(.minutes(1))) func `a`() {} }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "test run trait switched by the environment",
                source: "let live = ProcessInfo.processInfo.environment[\"LIVE\"] != nil\n@Test(.enabled(if: live)) func `a`() {}",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test run trait switched by the build mode",
                source: "#if !DEBUG\n@Test func `a`() {}\n#endif",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test run trait platform condition",
                source: "#if os(Linux)\n@Test func `a`() {}\n#endif",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "test run trait live target",
                source: "@Suite(.serialized, .timeLimit(.minutes(1))) struct `Stack Tests` {}",
                path: "Tests/Fixture Live Tests/Stack Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard let test = Manifest.Test(source), !test.live else { return [] }
            return `Testing Run Trait`.found(in: source.tree).map { found in
                source.record(at: found.position, severity: severity, identifier: "test run trait", message: found.message)
            }
        },
        repair: { source in
            guard let test = Manifest.Test(source), !test.live else { return .unchanged }
            let rewriter = TestingTimeLimitRewriter()
            let rewritten = rewriter.visit(source.tree)
            guard rewriter.changed else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten.description)])
        }
    )
}
