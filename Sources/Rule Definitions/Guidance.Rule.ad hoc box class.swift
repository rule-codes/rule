#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `ad hoc box class`: Self {
            Self(
                "ad hoc box class",
                statement: "ad-hoc `_Box` / `_Storage` reference wrapper duplicates the fleet's ownership atoms.",
                reason: "Prefer `Reference<T>` (shared mutable indirection) or `Owned<T>` (unique-owner indirection) from "
                    + "`swift-ownership` so the wrapper's ownership story is checked by the type system, not ad-hoc.",
                basis: .judgement("IMPL-107"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every class without an inheritance clause named Box, Storage, Wrap, Wrapper or Cell, with or without a "
                        + "leading underscore; a `final` `@usableFromInline` class and a file under a `Tests` directory are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "positive",
                        at: "Controls/AdHocBoxClass/Positive.swift",
                        "final class Storage {}"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Box Tests/Baseline.swift",
                        "final class Storage {}"
                    ),
                    .passes(
                        "unrelated name",
                        at: "Controls/AdHocBoxClass/UnrelatedName.swift",
                        "final class Inventory {}"
                    ),
                    .passes(
                        "inherited exemption",
                        at: "Controls/AdHocBoxClass/InheritedExemption.swift",
                        "final class Storage: ManagedBuffer<Int, Int> {}"
                    ),
                ]
            )
        }
    }
#endif
