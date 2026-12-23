#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var adapter: [Self] {
            [
                .`framework import`,
                .`owned api`,
            ]
        }
    }
#endif
