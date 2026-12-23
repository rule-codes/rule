#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var inTarget: Self {
            .holds(Guidance.Fact("in a target", test: Predicate { $0.target != nil }))
        }
    }
#endif
