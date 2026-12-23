#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var idiom: [Self] {
            [
                .`bounded index static capacity`,
                .`counter loop iteration`,
                .`existential parameter`,
                .`fatal error outside tests`,
                .`field copies`,
                .`for loop in result builder`,
                .`intermediate binding then return`,
                .`scan in loop`,
                .`sli literal`,
                .`standard sequence forEach`,
                .`statement where expression fits`,
                .`string utf8 scanning`,
                .`task sleep`,
                .`unknown default`,
            ]
        }
    }
#endif
