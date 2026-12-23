#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var unchecked: [Self] {
            [
                .`unchecked call site`
            ]
        }
    }
#endif
