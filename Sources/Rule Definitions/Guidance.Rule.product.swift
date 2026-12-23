#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var product: [Self] {
            [
                .`address as text`,
                .`ambient input`,
                .`area direction`,
                .`capital type name`,
                .`client contract`,
                .`concurrent requirement`,
                .`contract by hand`,
                .`contract route`,
                .`contract shadow`,
                .`core import`,
                .`executable declaration`,
                .`heavy dependency`,
                .`layer import`,
                .`live adapter in tests`,
                .`main actor in root`,
                .`markup as text`,
                .`nested package`,
                .`notification center`,
                .`preconcurrency import`,
                .`product isolation`,
                .`product root type`,
                .`route as text`,
                .`shell store`,
                .`stored task`,
                .`string catalog`,
                .`word outside words`,
                .`words value file`,
                .`xcode package reference`,
            ]
        }
    }
#endif
