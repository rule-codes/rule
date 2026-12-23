#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sql registry`: Self {
            let statement = "Every `#sql` outside a `… Schema` target is listed in `Lint.SQL.Exceptions` with a reason of one line."
            let reason = "The list shows what the query builders cannot express yet."
            return Self(
                "sql registry",
                statement: statement,
                reason: reason,
                basis: .judgement(nil),
                fix: "express it with the query builders, or move it into the `… Schema` target, or list it.",
                cases: [
                    .init(
                        "not listed",
                        "`#sql` in `‹declaration›` of `‹file›` is not listed. \(statement) \(reason) Fix: express it with the query "
                            + "builders, move it into the `… Schema` target, or list it as `.init(file: \"‹file›\", declaration: "
                            + "\"‹declaration›\", reason: \"…\")`."
                    ),
                    .init(
                        "site count",
                        "‹label› is listed with ‹listed› `#sql` site(s) but has ‹count›. \(statement) \(reason) Fix: set `sites: "
                            + "‹count›` after checking each site's reason, or remove the extra sites."
                    ),
                    .init(
                        "no sql in declaration",
                        "stale entry: ‹label› is listed, but that declaration has no `#sql` in this file. \(statement) \(reason) Fix: "
                            + "remove the entry, or correct its declaration to the identity this rule reports."
                    ),
                    .init("listed twice", "‹label›: listed more than once. \(statement) \(reason) Fix: keep one entry and set `sites:`."),
                    .init(
                        "empty reason",
                        "‹label›: the reason is empty. \(statement) \(reason) Fix: say in one line why the query builders cannot "
                            + "express it."
                    ),
                    .init("long reason", "‹label›: the reason spans more than one line. \(statement) \(reason) Fix: state it in one line."),
                    .init(
                        "unlinked missing API",
                        "‹label›: the reason names a missing API but carries no `rule-codes/sql#<n>` reference. \(statement) \(reason) "
                            + "Fix: file or find the issue in rule-codes/sql and cite it in the reason."
                    ),
                    .init(
                        "no sites",
                        "‹label›: `sites` is ‹sites›. \(statement) \(reason) Fix: list the number of `#sql` sites (at least 1)."
                    ),
                    .init(
                        "schema file",
                        "‹label›: stale entry: the file is in a `… Schema` target, where `#sql` needs no listing. \(statement) "
                            + "\(reason) Fix: remove the entry."
                    ),
                    .init(
                        "missing file",
                        "‹label›: stale entry: the file does not exist. \(statement) \(reason) Fix: remove the entry or correct its "
                            + "path (relative to the package root)."
                    ),
                ],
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
#endif
