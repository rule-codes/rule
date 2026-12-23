#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `namespace adoption typealias`: Self {
            Self(
                "namespace adoption typealias",
                statement: "same-leaf typealias is the namespace-adoption shape.",
                reason: "Confirm the higher-layer namespace declares ≥ 5 sibling types / extensions / methods on the adopted "
                    + "concept — otherwise this is a rename bridge per [API-NAME-004]. The alias also bridges the foreign "
                    + "namespace into the local one [PLAT-ARCH-018]: a type declared at `<local>.<aliased>.<NewName>` "
                    + "lands in the foreign module, where an existing type at the same path conflicts silently; check the "
                    + "foreign module before nesting there. Surfaced as a non-counting review prompt. (The "
                    + "parameterized-adoption idiom — a generic typealias forwarding its parameter(s) while binding the "
                    + "enclosing Self-type into the underlying generic — does not fire.)",
                basis: .judgement("API-NAME-004a"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every typealias to a member or module-selected type with the same name; a `Tests` directory, a conforming "
                        + "context and a generic alias that forwards a parameter and binds another are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "module selector",
                        at: "Sources/Naming Core/Span.swift",
                        "public typealias Span = Swift::Span"
                    ),
                    .passes(
                        "module selector in tests",
                        at: "Tests/Naming Core Tests/Span.swift",
                        "public typealias Span = Swift::Span"
                    ),
                    .breach(
                        "same leaf",
                        at: "Sources/Naming Core/SameLeaf.swift",
                        "public typealias Event = Kernel.Event"
                    ),
                    .passes(
                        "different leaf",
                        at: "Sources/Naming Core/DifferentLeaf.swift",
                        "public typealias SourceLocation = Text.Location"
                    ),
                    .passes(
                        "conforming context",
                        at: "Sources/Naming Core/ConformingContext.swift",
                        "extension Tagged: Collection { public typealias Index = Underlying.Index }"
                    ),
                ]
            )
        }
    }
#endif
