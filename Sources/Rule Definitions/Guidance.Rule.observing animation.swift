#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `observing animation`: Self {
            Self(
                "observing animation",
                statement: "A feature's `Observing(…)` ends in `.animation(…)`, so a change from the database animates where it lands.",
                reason: nil,
                basis: .judgement("A1"),
                fix: "`Observing(…).animation()`, after `.list(_:)` when the request can name the same list.",
                cases: [
                    .init(
                        "unanimated",
                        "A feature's `Observing(…)` ends in `.animation(…)`, so a change from the database animates where it lands. "
                            + "Here: ‹detail›. This rule checks for an `Observing(…)` whose chain of calls does not end in `.animation(…)` "
                            + "inside `@Feature` types, extensions of them, and every file of a target whose name ends in ` Feature`. A "
                            + "change from the database or a stream reaches the main actor on a later turn than the write, so it can only "
                            + "animate where it lands. Fix: `Observing(…).animation()`, after `.list(_:)` when the request can name the same "
                            + "list."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`Observing(…)` calls in feature code whose chain of calls has no `.animation(…)`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "observing without animation",
                        at: "Controls/ObservingUnanimated.swift",
                        """
                        @Feature struct Monitor {
                          var body: some Feature { Scope(\\.snapshot) { Observing<Spindles.Primary>(spindles) } }
                        }
                        """
                    ),
                    .passes(
                        "observing animated, after list",
                        at: "Controls/ObservingAnimated.swift",
                        """
                        @Feature struct Monitor {
                          var body: some Feature {
                            Scope(\\.snapshot) { Observing<Spindles.Primary>(spindles).animation() }
                            Scope(\\.rows) { Observing(library).list(\\.list).animation(.default) }
                          }
                        }
                        """
                    ),
                    .passes(
                        "observing state is not an observation",
                        at: "Controls/ObservingState.swift",
                        """
                        @Feature struct Monitor {
                          struct State { var snapshot = Observing<Spindles.Primary>.State(.init()) }
                        }
                        """
                    ),
                    .breach(
                        "observing without animation in an interface feature",
                        at: "Controls/InterfaceObservingUnanimated.swift",
                        """
                        @InterfaceFeature extension Rulings.Read: FeatureProtocol {
                          var body: some Feature.Protocol { Observing(self); Presenting(\\.page) }
                        }
                        """
                    ),
                    .passes(
                        "observing animated in an interface feature",
                        at: "Controls/InterfaceObservingAnimated.swift",
                        """
                        @InterfaceFeature extension Rulings.Read: FeatureProtocol {
                          var body: some Feature.Protocol { Observing(self).animation(); Presenting(\\.page) }
                        }
                        @Feature struct Inbox {
                          var body: some Feature.Protocol {
                            Scope(\\.listing) { Observing<Inbox.Primary>(inbox).list(\\.list).animation() }
                          }
                          struct State { var listing = Observing<Inbox.Primary>.State(.init()) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
