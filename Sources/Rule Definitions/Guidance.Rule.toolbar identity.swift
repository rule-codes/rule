#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `toolbar identity`: Self {
            Self(
                "toolbar identity",
                statement: "A toolbar has no identity of its own: no `.toolbar(id:)`, and no `.id` on a view that declares `.toolbar`.",
                reason: nil,
                basis: .judgement("T3"),
                fix: "one `.toolbar { }` per column root, with no `.id`.",
                cases: [
                    .init(
                        "identity",
                        "A toolbar has no identity of its own: no `.toolbar(id:)`, and no `.id` on a view that declares `.toolbar`. "
                            + "Here: ‹detail›. This rule checks for `.toolbar(id:)` and for `.id` on a view that declares `.toolbar` in "
                            + "types conforming to `View`, `ViewModifier` or a SwiftUI style protocol and in extensions of them (types "
                            + "conforming to `UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are exempt). A "
                            + "customizable toolbar or a toolbar owner whose identity changes makes items move and reappear. Fix: one "
                            + "`.toolbar { }` per column root, with no `.id`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`.toolbar(id:)`, and `.id` in one chain with `.toolbar`, in views",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "toolbar id and an id beside a toolbar",
                        at: "Controls/ToolbarIdentity.swift",
                        count: 2,
                        """
                        struct Detail: View {
                          var body: some View {
                            Text("A").toolbar(id: "main") { }
                            Text("B").toolbar { }.id(document)
                          }
                        }
                        """
                    ),
                    .passes(
                        "a toolbar, and an id elsewhere",
                        at: "Controls/ToolbarPlain.swift",
                        """
                        struct Detail: View {
                          var body: some View {
                            Text("A").toolbar { }
                            ScrollView { Text("B").id(Anchor.top) }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
