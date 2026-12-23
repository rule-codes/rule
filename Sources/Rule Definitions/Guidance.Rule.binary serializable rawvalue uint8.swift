#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `binary serializable rawvalue uint8`: Self {
            Self(
                "binary serializable rawvalue uint8",
                statement: "type conforms to `Binary.Serializable` / `Binary.Parseable` and stores `rawValue: UInt8`.",
                reason: "Per the W2 discrimination rubric (broader-l2-l3-byte-typing-gap-plan.md § Wave 2): if rawValue "
                    + "participates in arithmetic, KEEP `UInt8` and bridge via `.underlying`; if it's a bit-field / "
                    + "kind-tag / opaque byte, RETYPE storage to `Byte`.",
                basis: .judgement("API-BYTE-004"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `rawValue` annotated `UInt8` in a type that the same file declares or extends as "
                        + "`Binary.Serializable` or `Binary.Parseable`; a conformance in another file is not seen",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "conformer",
                        at: "Sources/Byte Core/ConformingUInt8.swift",
                        "public struct TypeOfService: Binary.Serializable { public let rawValue: UInt8 }"
                    ),
                    .passes(
                        "Byte",
                        at: "Sources/Byte Core/ConformingByte.swift",
                        "public struct TypeOfService: Binary.Serializable { public let rawValue: Byte }"
                    ),
                    .passes(
                        "nonconforming",
                        at: "Sources/Byte Core/NonconformingUInt8.swift",
                        "public struct TypeOfService { public let rawValue: UInt8 }"
                    ),
                ]
            )
        }
    }
#endif
