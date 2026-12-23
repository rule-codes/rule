#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `toolbar condition`: Self {
            Self(
                "toolbar condition",
                statement: "A toolbar builder includes or omits an item on a flag of the feature's state, never on an optional it unwraps or "
                    + "compares with `nil`.",
                reason: nil,
                basis: .judgement("T2"),
                fix: "give the state a flag, `canShare`, and test it.",
                applies: .always,
                check: .detector(
                    sees: "conditions in a view's `.toolbar` closure that unwrap an optional or compare with `nil`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "optional and nil",
                        at: "Controls/ToolbarCondition.swift",
                        count: 2,
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar {
                              if let note = store.note { ToolbarItem { Button("Share") { } } }
                              if store.draft != nil { ToolbarItem { Button("Send") { } } }
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "a state flag",
                        at: "Controls/ToolbarConditionFlag.swift",
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar { if store.canShare { ToolbarItem { Button("Share") { } } } }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
