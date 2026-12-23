#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var naming: [Self] {
            [
                .`ad hoc box class`,
                .`ascii identifier`,
                .`associated type shadows namespace`,
                .`bool public parameter`,
                .`compound identifier`,
                .`compound suite name`,
                .`compound type name`,
                .`diagnostic message format`,
                .`hoisted name underscore`,
                .`int public parameter`,
                .`macro expansion short name`,
                .`module selector spelling`,
                .`namespace adoption typealias`,
                .`nested tag`,
                .`phantom suppression`,
                .`property named flags`,
                .`redundant prefix`,
                .`single type namespace`,
                .`tag suffix`,
                .`type name capital`,
                .`unification typealias`,
                .`variable named impl`,
                .`manifest naming grammar`,
                .`path name grammar`,
                .`fleet word`,
            ]
        }
    }
#endif
