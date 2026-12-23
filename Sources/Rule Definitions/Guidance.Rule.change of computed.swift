#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `change of computed`: Self {
            Self(
                "change of computed",
                statement: "A view observes stored state with `onChange(of:)`, never a computed property of the feature's `State`.",
                reason: nil,
                basis: .judgement(nil),
                fix: "observe the stored properties it is made of.",
                cases: [
                    .init(
                        "observed",
                        "A view observes stored state with `onChange(of:)`, never a computed property of the feature's `State`. Here: "
                            + "‹detail›. This rule checks for `onChange(of: store.x)` where `x` is computed on a feature's `State` inside "
                            + "`@Feature` types, extensions of them, and every file of a target whose name ends in ` Feature`. The store "
                            + "evaluates the value on every body evaluation, not once per action. Fix: observe the stored properties it is "
                            + "made of."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`onChange(of: store.x)` in feature code where `x` is computed on a `State` declared in the package",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "onChange of a computed property",
                        at: "Controls/ChangeOfComputed.swift",
                        """
                        @Feature struct Monitor {
                          struct State { var a = 0; var b = 0; var total: Int { a + b } }
                          var body: some Feature {
                            EmptyFeature().onChange(of: store.total) { _, _, state in }
                          }
                        }
                        """
                    ),
                    .passes(
                        "onChange of stored state",
                        at: "Controls/ChangeOfStored.swift",
                        """
                        @Feature struct Monitor {
                          struct State { var a = 0; var b = 0; var total: Int { a + b } }
                          var body: some Feature {
                            EmptyFeature()
                              .onChange(of: store.a) { _, _, state in }
                              .onChange(of: store.settings.preferences.value?.agents) { _, _, state in }
                              .onChange(of: store.projection.total) { _, _, state in }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
