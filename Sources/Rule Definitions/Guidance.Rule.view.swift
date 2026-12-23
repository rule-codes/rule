#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var view: [Self] {
            [
                .`with animation`,
                .`animation modifier`,
                .`state identity`,
                .`view state`,
                .`view logic`,
                .`unanimated send`,
                .`unanimated binding`,
                .`collection reread`,
                .`toolbar identity`,
                .`toolbar hidden`,
                .`toolbar condition`,
                .`toolbar item style`,
                .`toolbar symbol`,
                .`animation curve`,
                .`view border`,
                .`row identity`,
            ]
        }
    }
#endif
