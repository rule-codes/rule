#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Lint_Rule_Test_Support
    import Linter_Rule_Rules
    import SwiftParser
    import Testing

    @testable import Linter_Product_Rules

    private let productRuleIDs: Swift::Set<Swift::String> = [
        "heavy dependency",
        "core import",
        "nested package",
        "client contract",
        "word outside words",
        "layer import",
        "main actor in root",
        "product isolation",
        "notification center",
        "markup as text",
        "address as text",
        "route as text",
        "markdown file",
        "product root type",
        "package readme",
        "package name affix",
        "executable declaration",
        "stored task",
        "concurrent requirement",
        "capital type name",
        "contract route",
        "shell store",
        "toolbar condition",
        "toolbar item style",
        "toolbar symbol",
        "animation curve",
        "view border",
        "row identity",
        "ui test target",
        "contract shadow",
        "contract by hand",
        "words value file",
        "string catalog",
        "preconcurrency import",
        "xcode package reference",
        "live adapter in tests",
        "area direction",
        "schema migration",
        "statement import",
        "test support sql",
        "write result",
        "feature suite isolation",
        "core seam",
        "sql seam",
        "presentation seam",
        "server seam",
        "store connection seam",
        "target role",
        "host boundary",
        "product edge",
        "leaf root",
        "instance dependency",
        "host repository",
        "intents store",
        "framework import",
        "owned api",
        "sql label",
        "sql string",
        "sql registry",
        "sql fragment",
        "sql edge",
        "store by hand",
        "grdb import",
        "fetch call",
        "unbounded fetch",
        "reduced fetch",
        "shaped returning",
        "query in loop",
        "fetched keys",
        "static condition",
        "offset page",
        "database closure type",
        "user defaults",
        "feature with animation",
        "observing animation",
        "unlanded modify",
        "derived state",
        "change of computed",
        "state library",
        "device check",
        "method sugar",
        "with animation",
        "animation modifier",
        "unanimated send",
        "unanimated binding",
        "collection reread",
        "toolbar identity",
        "state identity",
        "toolbar hidden",
        "view state",
        "view logic",
    ]

    extension Lint.Rule.Bundle {
        @Suite
        struct Test {
            @Suite struct Unit {}
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `the bundle is the rule bundle without its library rules, and every product rule`() {
            let universal = Swift::Set(Lint.Rule.Bundle.rule.map(\.rule.id.underlying))
            let enabled = Lint.Rule.Bundle.product.filter { $0.mode == .enabled }.map(\.rule.id.underlying)
            #expect(Swift::Set(enabled).subtracting(universal) == productRuleIDs)
            #expect(Lint.Rule.Bundle.library.isSubset(of: universal))
            #expect(Lint.Rule.Bundle.library.count == 8)
            #expect(Swift::Set(Lint.Rule.Bundle.product.map(\.rule.id.underlying)).isDisjoint(with: Lint.Rule.Bundle.library))
            let kept = Swift::Set(Lint.Rule.Bundle.rule.filter { $0.mode == .enabled }.map(\.rule.id.underlying)).subtracting(Lint.Rule.Bundle.library)
            #expect(kept.isSubset(of: Swift::Set(enabled)))
            #expect(enabled.count == Swift::Set(enabled).count)
            #expect(productRuleIDs.isDisjoint(with: universal))
        }

        @Test
        func `every control yields the applicability and findings it declares`() {
            for entry in Lint.Rule.Bundle.product {
                for control in entry.rule.controls {
                    let observation = entry.rule.observe(
                        Lint.Source.parsed(
                            from: control.source,
                            file: Lint.Source.Name(control.path.portable),
                            types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                            index: control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
                        ),
                        .warning
                    )
                    #expect(
                        observation.applicability == control.applicability,
                        "\(entry.rule.id.underlying): \(control.id.underlying)"
                    )
                    if control.applicability == .applicable {
                        #expect(
                            observation.findings.count == control.expectation.count,
                            "\(entry.rule.id.underlying): \(control.id.underlying) gives \(observation.findings.count)"
                        )
                    }
                }
            }
        }
    }
#endif
