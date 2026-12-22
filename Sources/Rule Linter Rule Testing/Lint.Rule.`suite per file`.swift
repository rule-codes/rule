public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `suite per file` = Lint.Rule(
        id: "suite per file",
        default: .note,
        controls: [
            .init(
                id: "suite per file top-level suite named like the file",
                source: "@Suite struct `Stack+Equatable Tests` {\n    @Test func `equal`() { #expect(Stack() == Stack()) }\n}",
                path: "Tests/Fixture Tests/Stack+Equatable Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "suite per file extension of the one suite",
                source: "@Suite struct `Stack Tests` {}\nextension `Stack Tests` { @Test func `empty`() {} }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "suite per file helpers only",
                source: "struct Log { var lines: [String] = [] }",
                path: "Tests/Fixture Tests/Log.swift",
                expectation: .clean
            ),
            .init(
                id: "suite per file category suites",
                source: "@Suite struct `Stack Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {} }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "suite per file suite nested in the type",
                source: "extension Stack { @Suite struct Test { @Test func `empty`() {} } }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "suite per file suite named unlike the file",
                source: "@Suite struct `Heap Tests` { @Test func `empty`() {} }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "suite per file test outside a suite",
                source: "@Test func `empty`() {}",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "suite per file allocation counts",
                source: "extension Allocations { @Test func `Stack.push`() {} }",
                path: "Tests/Allocations/Fixture/Allocations+Stack Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard let test = Manifest.Test(source) else { return [] }
            let outline = `Testing Outline`(of: source.tree)
            guard !outline.isEmpty, !outline.keepsForm(named: test.stem) else { return [] }
            var found = outline.suites.filter { !($0.top && $0.name == test.stem) }.map { suite in
                (
                    suite.position,
                    "[suite per file]: a test file holds one suite, at top level and named like the file: "
                        + "`@Suite struct \\`\(test.stem)\\``. `\(suite.names.joined(separator: "."))` is "
                        + (suite.top ? "named otherwise." : "nested; put its tests in that one suite.")
                )
            }
            if let loose = outline.loose.first {
                found.append(
                    (
                        loose,
                        "[suite per file]: this test is in no suite of its file. Put it in the file's one top-level "
                            + "suite, `@Suite struct \\`\(test.stem)\\``."
                    )
                )
            }
            return found.map { source.record(at: $0.0, severity: severity, identifier: "suite per file", message: $0.1) }
        },
        repair: { source in testingSuitePerFileRepair(source) }
    )
}
