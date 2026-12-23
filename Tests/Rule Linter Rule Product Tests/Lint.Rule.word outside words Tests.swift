#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `word outside words Tests` {
            @Test
            func `words in Text and Label of a view are flagged`() {
                let findings = Lint.Rule.`word outside words`.findings(
                    """
                    import SwiftUI
                    struct Survey: View {
                        var body: some View {
                            Text("Ask a question")
                            Label("Archive", systemImage: "archivebox")
                            Text("\\(count)")
                            Text(words.title)
                        }
                    }
                    """,
                    at: "Sources/Census SwiftUI/Survey.swift"
                )
                #expect(findings.count == 2)
                #expect(findings.first?.message.contains("`Text(\"Ask a question\")`") == true)
            }

            @Test
            func `a file without SwiftUI is not judged`() {
                let observation = Lint.Rule.`word outside words`.observation(
                    "let text = Text(\"Ask\")",
                    at: "Sources/Census HTML/Page.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
