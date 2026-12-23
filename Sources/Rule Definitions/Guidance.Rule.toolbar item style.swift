#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `toolbar item style`: Self {
            Self(
                "toolbar item style",
                statement: "A toolbar item is a plain control with a title: the system draws its glass, background, tint, size, place and "
                    + "opacity, and an empty label or `EmptyView` is no item.",
                reason: nil,
                basis: .judgement("T3"),
                fix: "take the modifier off, and leave an item out with `if` over the feature's state.",
                applies: .always,
                check: .detector(
                    sees: "style modifiers, empty labels and `EmptyView()` inside toolbar builders of views",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "styled and empty items",
                        at: "Controls/ToolbarItemStyle.swift",
                        count: 4,
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar {
                              ToolbarItem { Button("Share") { }.tint(.blue).frame(width: 44) }
                              ToolbarItem { EmptyView() }
                              ToolbarItem { Label("", systemImage: "square.and.arrow.up") }
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "plain items",
                        at: "Controls/ToolbarItemPlain.swift",
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar { ToolbarItem { Button("Share", systemImage: "square.and.arrow.up") { } } }
                              .background(.thinMaterial)
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
