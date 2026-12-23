#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unlanded modify`: Self {
            Self(
                "unlanded modify",
                statement: "A `store.modify { }` after an `await` says how it lands: `.animated` or `.immediate`.",
                reason: nil,
                basis: .judgement("A2"),
                fix: "say how it lands, `try store.modify(.animated) { }`, or `.immediate` for a frame of a picture or a value read "
                    + "before anything is shown.",
                cases: [
                    .init(
                        "after an await",
                        "A `store.modify { }` after an `await` says how it lands: `.animated` or `.immediate`. Here: ‹detail›. This "
                            + "rule checks for `store.modify { }` after an `await` in a `store.addTask` closure inside `@Feature` types, "
                            + "extensions of them, and every file of a target whose name ends in ` Feature`. Such a change lands outside the "
                            + "transaction of the send that started it. Fix: say how it lands, `try store.modify(.animated) { }`, or "
                            + "`.immediate` for a frame of a picture or a value read before anything is shown."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`store.modify { }` with no animation argument after an `await` in a `store.addTask` closure of feature code",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "plain modify after an await",
                        at: "Controls/UnlandedModify.swift",
                        """
                        @Feature struct Report {
                          var body: some Feature {
                            Update { state, action in
                              store.addTask {
                                let crash = await crashes.latest()
                                try store.modify { $0.crash = crash }
                              }
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "landed modify, and a modify before any await",
                        at: "Controls/LandedModify.swift",
                        """
                        @Feature struct Report {
                          var body: some Feature {
                            Update { state, action in
                              store.addTask {
                                try store.modify { $0.loading = true }
                                let crash = await crashes.latest()
                                try store.modify(.animated) { $0.crash = crash }
                                try store.modify(.immediate) { $0.frame = 0 }
                                try store.modify(animation: .spring) { $0.pill = true }
                              }
                            }
                          }
                        }
                        """
                    ),
                    .breach(
                        "plain modify after an await in swift-feature",
                        at: "Controls/UnlandedModifyFeature.swift",
                        """
                        @Feature struct Report {
                          var body: some Feature.Protocol {
                            Update { state, action in
                              store.addTask {
                                let crash = await crashes.latest()
                                store.modify { $0.crash = crash }
                              }
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "landed modify without try in swift-feature",
                        at: "Controls/LandedModifyFeature.swift",
                        """
                        @Feature struct Report {
                          var body: some Feature.Protocol {
                            Update { state, action in
                              store.addTask {
                                store.modify { $0.loading = true }
                                let crash = await crashes.latest()
                                store.modify(.animated) { $0.crash = crash }
                                store.modify(.immediate) { $0.frame = 0 }
                                store.modify(animation: .spring) { $0.pill = true }
                              }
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
