#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var allocation: [Self] {
            [
                .`transform then reduce`,
                .`sort then extreme`,
                .`array of literal count`,
                .`array of utf8 view`,
                .`transform then join`,
                .`append loop without reserve`,
                .`split then pick`,
                .`actor call in loop`,
            ]
        }
    }
#endif
