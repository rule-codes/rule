#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `toolbar symbol`: Self {
            Self(
                "toolbar symbol",
                statement: "A toolbar names each symbol once, plain and with a title: no `.circle` symbol, `ellipsis` only for an overflow "
                    + "menu, and no image without a title.",
                reason: nil,
                basis: .judgement("T4"),
                fix: "`Button(\"Share\", systemImage: \"square.and.arrow.up\")`.",
                applies: .always,
                check: .detector(
                    sees: "the symbols and untitled images of a view's `.toolbar` closure",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "circle, ellipsis, twice and untitled",
                        at: "Controls/ToolbarSymbol.swift",
                        count: 4,
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar {
                              ToolbarItem { Button("Add", systemImage: "plus.circle") { } }
                              ToolbarItem { Button("More", systemImage: "ellipsis") { } }
                              ToolbarItem { Button("Share", systemImage: "square.and.arrow.up") { } }
                              ToolbarItem { Button { } label: { Image(systemName: "square.and.arrow.up") } }
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "plain symbols and an overflow menu",
                        at: "Controls/ToolbarSymbolPlain.swift",
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar {
                              ToolbarItem { Button("Add", systemImage: "plus") { } }
                              ToolbarItem { Menu("More", systemImage: "ellipsis") { Button("Rename") { } } }
                            }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
