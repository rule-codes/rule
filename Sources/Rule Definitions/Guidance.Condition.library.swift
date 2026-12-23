#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var library: Self {
            .holds(
                Guidance.Fact(
                    "in a library layer of the fleet",
                    test: Predicate { place in
                        place.repository.map { ["atom", "standard", "composition", "extensions"].contains($0.kind) } ?? false
                    }
                )
            )
        }
    }
#endif
