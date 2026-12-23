#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unfailing test` = Lint.Rule(.`unfailing test`, default: .note) { source in
            guard Manifest.Test(source) != nil else { return [] }
            let tests = Lint.Syntax.collect(
                FunctionDeclSyntax.self,
                in: source.tree,
                where: { testingHasAttribute($0.attributes, named: "Test") }
            )
            guard !tests.isEmpty else { return [] }
            var helpers = `Testing Helpers`(in: source.tree)
            if let root = Lint.Rule.Scope.File.root(of: source) { helpers.merge(.under(root: root)) }
            let able = helpers.able
            return tests.compactMap { test in
                guard let body = test.body else { return nil }
                let checks = `Testing Helpers`.Checks(in: body)
                guard !checks.direct, able.isDisjoint(with: checks.called) else { return nil }
                return Lint.Rule.Site(
                    test.name,
                    case: checks.trivial ? "trivial" : "no expectation",
                    ["name": Manifest.Test.plain(test.name.text)]
                )
            }
        }
    }
#endif
