public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unfailing test` = Lint.Rule(
        id: "unfailing test",
        default: .note,
        controls: [
            .init(
                id: "unfailing test without an expectation",
                source: "@Test func `runs`() { _ = Stack() }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unfailing test literal and itself",
                source: "@Test func `a`() { #expect(true) }\n@Test func `b`() { #expect(stack == stack) }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "unfailing test known answer",
                source: "@Test func `empty`() { #expect(Stack().count == 0) }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "unfailing test helper that expects",
                source: "func hold(_ stack: Stack) { #expect(stack.count == 0) }\n@Test func `empty`() { hold(Stack()) }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "unfailing test law call",
                source: "@Test func `laws`() async { await Stack.Laws.hold(for: Stack()) }",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard Manifest.Test(source) != nil else { return [] }
            let tests = Lint.Syntax.collect(FunctionDeclSyntax.self, in: source.tree, where: { testingHasAttribute($0.attributes, named: "Test") })
            guard !tests.isEmpty else { return [] }
            var helpers = `Testing Helpers`(in: source.tree)
            if let root = Lint.Rule.Scope.File.root(of: source) { helpers.merge(.under(root: root)) }
            let able = helpers.able
            return tests.compactMap { test in
                guard let body = test.body else { return nil }
                let checks = `Testing Helpers`.Checks(in: body)
                guard !checks.direct, able.isDisjoint(with: checks.called) else { return nil }
                return source.record(
                    at: test.name,
                    severity: severity,
                    identifier: "unfailing test",
                    message: "[unfailing test]: the test `\(Manifest.Test.plain(test.name.text))` holds no expectation "
                        + "that can fail"
                        + (checks.trivial ? ": it compares a literal, or a value with itself. " : ". ")
                        + "Expect a known answer with `#expect`, or call a law."
                )
            }
        }
    )
}
