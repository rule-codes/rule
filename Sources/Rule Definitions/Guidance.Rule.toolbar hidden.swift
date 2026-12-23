#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `toolbar hidden`: Self {
            Self(
                "toolbar hidden",
                statement: "A toolbar item is included or omitted, never hidden with `.hidden()`.",
                reason: nil,
                basis: .judgement("T3"),
                fix: "include or omit the item with `if` over `store` state inside the builder.",
                cases: [
                    .init(
                        "hidden",
                        "A toolbar item is included or omitted, never hidden with `.hidden()`. Here: ‹detail›. This rule checks for "
                            + "`.hidden()` inside a `toolbar { }`, `ToolbarItem` or `ToolbarItemGroup` builder, in types conforming to "
                            + "`View`, `ViewModifier` or a SwiftUI style protocol and in extensions of them (types conforming to "
                            + "`UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are exempt). A hidden toolbar item "
                            + "still takes its slot. Fix: include or omit the item with `if` over `store` state inside the builder."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`.hidden()` with no argument inside a toolbar builder of a view",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "item",
                        at: "Controls/ToolbarHidden.swift",
                        """
                        struct Screen: View {
                          var body: some View {
                            List { }.toolbar { ToolbarItem { Button("Edit") { }.hidden() } }
                          }
                        }
                        """
                    ),
                    .passes(
                        "visibility argument",
                        at: "Controls/ToolbarHiddenVisibility.swift",
                        """
                        struct Screen: View {
                          var body: some View { List { }.toolbar(.hidden, for: .navigationBar) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
