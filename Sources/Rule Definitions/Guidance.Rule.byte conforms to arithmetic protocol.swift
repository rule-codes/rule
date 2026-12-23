#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `byte conforms to arithmetic protocol`: Self {
            Self(
                "byte conforms to arithmetic protocol",
                statement: "`Byte` MUST NOT conform to a stdlib arithmetic protocol.",
                reason: "Per the byte-arithmetic conformance note v1.0.0, `Byte` carries byte-domain identity, NOT "
                    + "arithmetic. Migration paths: (a) if the rawValue participates in arithmetic (`- 1`, `* 4`, modular "
                    + "roll-over), keep `rawValue: UInt8` and bridge via `.underlying`; (b) if the rawValue is a bit-field "
                    + "/ kind-tag / opaque byte, retype storage to `Byte` and remove the arithmetic conformance.",
                basis: .judgement("API-BYTE-002"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the inheritance clause of an extension of `Byte` or of a struct named `Byte`, for the names of the "
                        + "stdlib arithmetic protocols",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "Byte",
                        at: "Sources/Byte Core/ByteArithmetic.swift",
                        "extension Byte: AdditiveArithmetic {}"
                    ),
                    .passes(
                        "Sendable",
                        at: "Sources/Byte Core/ByteSendable.swift",
                        "extension Byte: Sendable {}"
                    ),
                    .passes(
                        "UInt8",
                        at: "Sources/Byte Core/UInt8Arithmetic.swift",
                        "extension UInt8: AdditiveArithmetic {}"
                    ),
                ]
            )
        }
    }
#endif
