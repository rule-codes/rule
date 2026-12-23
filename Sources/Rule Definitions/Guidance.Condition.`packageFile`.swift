public import Lint_Place

extension Guidance.Condition<Lint.Place> {
    public static var packageFile: Self {
        .holds(
            Guidance.Fact("a file named Package.swift", test: Predicate { $0.path.underlying == "Package.swift" || $0.path.underlying.hasSuffix("/Package.swift") })
        )
    }
}
