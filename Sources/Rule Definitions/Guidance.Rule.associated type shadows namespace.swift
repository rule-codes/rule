#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `associated type shadows namespace`: Self {
            Self(
                "associated type shadows namespace",
                statement: "an associated type or nested type declared directly in a protocol or extension has the same name as "
                    + "its enclosing namespace root; use a top-level protocol typealias at conformance sites so the nested "
                    + "name does not shadow the namespace.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every associated type, nested type or typealias with the name of the root of the protocol or extension that "
                        + "directly holds it; one inside a struct, class, enum or actor is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "violation",
                        at: "Sources/Naming Core/Coder.Codable.swift",
                        "extension Coder { protocol Codable { associatedtype Coder } }"
                    ),
                    .passes(
                        "top level alias",
                        at: "Sources/Naming Core/Coding.swift",
                        "public typealias Coding = Coder.Protocol"
                    ),
                    .breach(
                        "nested type near miss",
                        at: "Sources/Naming Core/Coder.Codable.Coder.swift",
                        "extension Coder.Codable { struct Coder {} }"
                    ),
                ]
            )
        }
    }
#endif
