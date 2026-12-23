#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var packageFile: Self {
            .holds(
                Guidance.Fact("a file named Package.swift", test: Predicate { $0.path.portable == "Package.swift" || $0.path.portable.hasSuffix("/Package.swift") })
            )
        }
    }
#endif
