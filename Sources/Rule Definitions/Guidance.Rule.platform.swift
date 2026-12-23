#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var platform: [Self] {
            [
                .`c type in public api`,
                .`dead case per platform`,
                .`platform layer import`,
                .`compound platform namespace root`,
                .`optimize suppression attribute`,
                .`optionset shell pattern`,
                .`canimport conditional`,
                .`swift protocol qualification`,
                .`platform framework import`,
                .`c library selection`,
                .`platform namespace`,
                .`platform one system`,
                .`platform standard name`,
                .`libc import in composition`,
            ]
        }
    }
#endif
