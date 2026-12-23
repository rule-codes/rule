#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var closure: [Self] {
            [
                .`configuration before content`,
                .`lifecycle order`,
                .`parameter position`,
                .`unlabeled lifecycle closure`,
            ]
        }
    }
#endif
