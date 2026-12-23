#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Testing
    import SwiftParser
    import Testing

    @Suite struct `Lint.Rule Tests` {
        @Test(
            arguments: [
                Lint.Rule.`suite per file`, .`test file source`, .`testable import`, .`unfailing test`, .`unchecked test`,
                .`untimed test`, .`test run trait`, .`recorded reference`, .`partial rendering`,
            ].flatMap { rule in rule.controls.map { (rule, $0) } }
        )
        func `each example gives the findings it states`(rule: Lint.Rule, control: Lint.Rule.Control) {
            let tree = Parser.parse(source: control.source)
            let parsed = Lint.Source.parsed(from: control.source, file: Lint.Source.Name(control.path.underlying), path: control.path)
            let index = control.index(tree: tree) { Parser.parse(source: $0) }
            let source = Lint.Source.Parsed(file: parsed.file, path: parsed.path, tree: parsed.tree, converter: parsed.converter, index: index)
            #expect(rule.observe(source, .warning).findings.count == control.expectation.count, "\(control.id)")
        }
    }
#endif
