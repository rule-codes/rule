public import Lint_Place

extension Guidance.Rule<Lint.Place> {
    public static var `sql registry`: Self {
        Self(
            "sql registry",
            statement: "Every `#sql` outside a `… Schema` target is listed in `Lint.SQL.Exceptions` with a reason of one line.",
            reason: "The list shows what the query builders cannot express yet.",
            basis: .judgement(nil),
            fix: "express it with the query builders, or move it into the `… Schema` target, or list it.",
            applies: .not(.any([.tests, .target(ending: " Schema")])),
            check: .detector(
                sees: "a `#sql` that is not listed, a listed one that is gone or has another number of sites, and a "
                    + "reason that is empty, longer than one line, or says \"missing\" or \"lacks\" without a "
                    + "`rule-codes/sql#<n>` link; not whether the reason is sound",
                repair: .cheap
            ),
            examples: [
                .breach(
                    "unlisted site",
                    at: "Sources/Controls/SQLRegistry.swift",
                    """
                    extension Library {
                      func pending() -> SQLQueryExpression<Bool> { #sql("\\"pending\\"") }
                    }
                    """
                ),
                .outside(
                    "schema target",
                    at: "Sources/Controls Schema/Version1.swift",
                    """
                    enum Version1 {
                      static let table = #sql("CREATE TABLE item (id INTEGER PRIMARY KEY)")
                    }
                    """
                ),
            ]
        )
    }
}
