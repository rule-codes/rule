#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `throws`: [Self] {
            [
                .`callback result over throws thunk`,
                .`do throws for typed catch with throw`,
                .`do throws for typed catch`,
                .`hoisted error in public throws`,
                .`lifecycle typealias review`,
                .`phantom generic error in typed throws`,
                .`result wrapper for rethrows shim`,
                .`closure typed throws annotation`,
                .`untyped throws`,
            ]
        }
    }
#endif
