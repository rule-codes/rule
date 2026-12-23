#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var testing: [Self] {
            [
                .`unchecked test`,
                .`untimed test`,
                .`test file suffix`,
                .`test function naming`,
                .`performance suite serialized`,
                .`test display name string`,
                .`suite per file`,
                .`test file source`,
                .`testable import`,
                .`unfailing test`,
                .`test run trait`,
                .`recorded reference`,
                .`partial rendering`,
                .`benchmark timed required`,
            ]
        }
    }
#endif
