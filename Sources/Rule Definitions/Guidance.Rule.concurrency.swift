#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var concurrency: [Self] {
            [
                .`detached task`,
                .`discarded task`,
                .`isolation assumption`,
                .`legacy lock`,
                .`lock value escape`,
                .`lock without reason`,
                .`nonstandard lock`,
                .`retained self in task loop`,
                .`state split across await`,
                .`unchecked sendable without reason`,
                .`unconditional unchecked sendable`,
            ]
        }
    }
#endif
