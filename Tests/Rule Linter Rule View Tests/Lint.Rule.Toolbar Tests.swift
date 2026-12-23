#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_View

    @Suite
    struct `Toolbar Tests` {
        @Suite struct Unit {}
        @Suite struct Integration {}
    }

    extension `Toolbar Tests` {
        static func findings(
            _ rule: Lint.Rule,
            _ source: Swift::String,
            file: Swift::String = "Sources/Almanac SwiftUI/Screen.swift"
        ) -> [Diagnostic.Record] {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }

        static func view(_ body: Swift::String) -> Swift::String {
            """
            struct Screen: View {
              let store: StoreOf<Feature>
              var body: some View {
                \(body)
              }
            }
            """
        }
    }

    extension `Toolbar Tests`.Unit {
        @Test
        func `hidden inside toolbar builders fires`() {
            let source = `Toolbar Tests`.view(
                """
                List { }
                      .toolbar { Button("A") { }.hidden() }
                      .toolbar(content: { ToolbarItem { Text("B").hidden() } })
                    ToolbarItemGroup(placement: .primaryAction) { Text("C").hidden() }
                """
            )
            #expect(`Toolbar Tests`.findings(.`toolbar hidden`, source).count == 3)
        }

        @Test
        func `hidden outside a toolbar and visibility argument do not fire`() {
            let source = `Toolbar Tests`.view(
                """
                Text("A").hidden()
                    List { }.toolbar(.hidden, for: .navigationBar).toolbarVisibility(.hidden)
                """
            )
            #expect(`Toolbar Tests`.findings(.`toolbar hidden`, source).isEmpty)
        }
    }

    extension `Toolbar Tests`.Integration {
        @Test
        func `controls hold for every rule`() {
            for rule in [Lint.Rule.`toolbar hidden`] {
                let outcomes = rule.outcomes()
                #expect(outcomes.contains { $0.expected.count > 0 }, "\(rule.id)")
                for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Toolbar Tests`.Unit {
        @Test
        func `view modifiers and styles are checked as views are`() {
            let declarations = [
                "struct Highlight: ViewModifier {\n  @State var on = false\n  func body(content: Content) -> some View { content }\n}",
                "struct Row: ButtonStyle {\n  @State var on = false\n  func makeBody(configuration: Configuration) -> some View { configuration.label }\n}",
                "struct Panel: DisclosureGroupStyle {\n  @State var on = false\n  func makeBody(configuration: Configuration) -> some View { configuration.label }\n}",
            ]
            for declaration in declarations {
                let source = Lint.Source.parsed(from: declaration, file: "Sources/Almanac SwiftUI/Style.swift")
                let hits = Lint.SwiftUI.Visitor.hits(in: source.tree, index: Lint.Rule.Scope.Index.of(source))
                #expect(hits.contains { $0.kind == .viewState }, "\(declaration)")
            }
        }
    }
#endif
