#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `derived state`: Self {
            Self(
                "derived state",
                statement: "A feature's `State` stores what it derives from a collection; no computed property filters, maps, sorts, groups "
                    + "or searches one.",
                reason: nil,
                basis: .judgement(nil),
                fix: "store the derived value and compute it once per input change, in `onChange` of its stored inputs; or let SQL "
                    + "derive it (S1).",
                cases: [
                    .init(
                        "computed",
                        "A feature's `State` stores what it derives from a collection; no computed property filters, maps, sorts, "
                            + "groups or searches one. Here: ‹detail›. This rule checks for a computed property on a feature's `State` that "
                            + "filters, maps, sorts, groups or searches a collection inside `@Feature` types, extensions of them, and every "
                            + "file of a target whose name ends in ` Feature`. It runs on every read, and a view reading it re-runs it on "
                            + "every body evaluation. Fix: store the derived value and compute it once per input change, in `onChange` of "
                            + "its stored inputs; or let SQL derive it (S1)."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "computed properties of a `State` in feature code whose body calls a collection algorithm or a search, or "
                        + "builds a `Dictionary`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a computed collection on State",
                        at: "Controls/DerivedState.swift",
                        count: 3,
                        """
                        @Feature struct Monitor {
                          struct State {
                            var snapshot: [Entry] = []
                            var entries: [Entry] { snapshot.filter { !$0.hidden } }
                          }
                        }
                        extension Monitor.State {
                          var stuck: [Entry] { entries.sorted { $0.age < $1.age } }
                          var waiting: Entry? { entries.first { $0.waiting } }
                        }
                        """
                    ),
                    .passes(
                        "a stored collection, and computed reads that build nothing",
                        at: "Controls/StoredState.swift",
                        """
                        @Feature struct Monitor {
                          struct State {
                            var entries: [Entry] = []
                            var sampled: Bool { snapshot != nil }
                            var shown: Shown { preferences.value ?? Shown() }
                            var count: Int { entries.count }
                            var mail: URL? { report.crash.flatMap { feedback($0) }.map { $0 } }
                          }
                          func project(_ state: inout State) { state.entries = state.snapshot.filter { $0.shown } }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
