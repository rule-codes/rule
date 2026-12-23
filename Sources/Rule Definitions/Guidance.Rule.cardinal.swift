#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var cardinal: [Self] {
            [
                .`count minus one`,
                .`zero or one literal`,
            ]
        }
    }
#endif
