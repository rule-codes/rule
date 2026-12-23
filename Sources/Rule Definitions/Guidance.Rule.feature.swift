#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var feature: [Self] {
            [
                .`method sugar`,
                .`feature suite isolation`,
                .`user defaults`,
                .`feature with animation`,
                .`observing animation`,
                .`unlanded modify`,
                .`derived state`,
                .`change of computed`,
                .`device check`,
                .`state library`,
            ]
        }
    }
#endif
