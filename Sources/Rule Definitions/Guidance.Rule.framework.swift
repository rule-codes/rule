#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var framework: [Self] {
            [
                .`suite categories`,
                .`xcuitest reference`,
                .`xctest case`,
                .`xctest import`,
            ]
        }
    }
#endif
