#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `try`: [Self] {
            [
                .`try optional`,
                .`unchecked try outside tests`,
            ]
        }
    }
#endif
