#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var rawValue: [Self] {
            [
                .`bitpattern rawvalue chain`,
                .`chained rawvalue access`,
                .`tagged extension public init`,
                .`tagged unchecked with typed alternative`,
                .`raw value access`,
            ]
        }
    }
#endif
