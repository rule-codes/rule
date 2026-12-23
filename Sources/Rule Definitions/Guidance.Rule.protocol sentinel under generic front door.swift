#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `protocol sentinel under generic front door`: Self {
            Self(
                "protocol sentinel under generic front door",
                statement: "this `Protocol` sentinel is nested under a carrier that a public GENERIC top-level `typealias` "
                    + "fronts.",
                reason: "Member-type lookup through an unbound-generic-alias base never resolves a nested member on any "
                    + "toolchain (rule-codes/toolchain-issues#60), so the front door's consumer-facing spelling "
                    + "(`FrontDoor<T>.Protocol`) cannot reach this member. Hoist the protocol to a non-generic top-level "
                    + "name instead (the `Store`/`Storage<Allocation>` precedent in storage), retaining a non-generic "
                    + "compatibility alias if needed.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `Protocol` member in an extension of a type that a public generic `typealias` of the same file names",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "generic alias",
                        at: "Sources/Structure Core/Array.Protocol.swift",
                        "public typealias Array<Element> = __Array<Element>\n"
                            + "extension __Array { typealias `Protocol` = __ArrayProtocol }"
                    ),
                    .passes(
                        "nominal carrier",
                        at: "Sources/Structure Core/Store.Protocol.swift",
                        "public struct Store {}\n"
                            + "extension Store { typealias `Protocol` = StoreProtocol }"
                    ),
                    .passes(
                        "different carrier",
                        at: "Sources/Structure Core/Store.Protocol.swift",
                        "public typealias Array<Element> = __Array<Element>\n"
                            + "extension Store { typealias `Protocol` = StoreProtocol }"
                    ),
                ]
            )
        }
    }
#endif
