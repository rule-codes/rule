#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `uint8 conforms to byte protocol`: Self {
            Self(
                "uint8 conforms to byte protocol",
                statement: "`UInt8` MUST NOT conform to `Byte.\\`Protocol\\``.",
                reason: "The stdlib raw arithmetic carrier (`UInt8`) and the rule.codes byte-domain twin (`Byte`) are "
                    + "sibling-form per the byte-protocol capability-marker note v1.1.0; adding the conformance dissolves "
                    + "the separation. Either remove the conformance or migrate consumers to `Byte` substrate.",
                basis: .judgement("API-BYTE-001"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an extension of `UInt8` whose inheritance clause names `Byte.Protocol`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "UInt8",
                        at: "Sources/Byte Core/UInt8Conformance.swift",
                        "extension UInt8: Byte.`Protocol` {}"
                    ),
                    .passes(
                        "Sendable",
                        at: "Sources/Byte Core/SendableConformance.swift",
                        "extension UInt8: Sendable {}"
                    ),
                    .passes(
                        "Byte",
                        at: "Sources/Byte Core/ByteConformance.swift",
                        "extension Byte: Byte.`Protocol` {}"
                    ),
                ]
            )
        }
    }
#endif
