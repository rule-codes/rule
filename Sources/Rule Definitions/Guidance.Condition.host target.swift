#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var `host target`: Self {
            .all([
                .not(.tests),
                .holds(
                    Guidance.Fact(
                        "in a Host target",
                        test: Predicate { place in place.target?.split(separator: " ").last == "Host" }
                    )
                ),
            ])
        }
    }
#endif
