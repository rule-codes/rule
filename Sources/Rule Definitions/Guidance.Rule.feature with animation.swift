#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `feature with animation`: Self {
            Self(
                "feature with animation",
                statement: "A feature names no SwiftUI type: no `withAnimation`.",
                reason: nil,
                basis: .judgement("A1"),
                fix: "a change from the database or a stream animates through `Observing(...).animation()`; state an effect sets after "
                    + "an `await` lands through `store.modify(.animated) { }`; a gesture animates in the view, `withAnimation { "
                    + "store.send(...) }`.",
                cases: [
                    .init(
                        "call",
                        citing: ["A1", "A2"],
                        "A feature names no SwiftUI type: no `withAnimation`. Here: ‹detail›. This rule checks for `withAnimation` "
                            + "calls inside `@Feature` types, extensions of them, and every file of a target whose name ends in ` Feature`. "
                            + "A feature names no SwiftUI type. Fix: a change from the database or a stream animates through "
                            + "`Observing(...).animation()`; state an effect sets after an `await` lands through `store.modify(.animated) { "
                            + "}`; a gesture animates in the view, `withAnimation { store.send(...) }`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`withAnimation` calls inside `@Feature` types, extensions of them, and the files of ` Feature` targets",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in feature",
                        at: "Controls/FeatureWithAnimation.swift",
                        """
                        @Feature struct Sweep {
                          func flag() { withAnimation { } }
                        }
                        """
                    ),
                    .passes(
                        "outside feature",
                        at: "Controls/FeatureWithAnimationOutside.swift",
                        """
                        struct Helper {
                          func flag() { withAnimation { } }
                        }
                        """
                    ),
                    .breach(
                        "in a swift-feature target",
                        at: "Sources/Lookout Feature/Inbox.swift",
                        """
                        import Feature
                        struct Helper {
                          func flag() { withAnimation { } }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
