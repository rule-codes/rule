#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `binary serializable uint8 witness`: Self {
            Self(
                "binary serializable uint8 witness",
                statement: "`Binary.Serializable` / `Binary.Parseable` witness uses `Buffer.Element == UInt8` (or "
                    + "`Source.Element == UInt8`).",
                reason: "The protocol surface is now Byte-typed (Wave 2, swift-binary@b121c0e). Retype the where-clause to "
                    + "`== Byte`. If this is a stdlib-interop forwarder, add `@_disfavoredOverload` per [API-BYTE-006].",
                basis: .judgement("API-BYTE-003"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `serialize`, `parse` or initializer in an extension of a `Binary.Serializable` or "
                        + "`Binary.Parseable` whose `where` clause equates an element with `UInt8`; one with "
                        + "`@_disfavoredOverload` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "UInt8",
                        at: "Sources/Byte Core/UInt8Witness.swift",
                        "extension Foo: Binary.Serializable { public static func "
                            + "serialize<Buffer: RangeReplaceableCollection>(_ value: Self, into buffer: inout Buffer) "
                            + "where Buffer.Element == UInt8 {} }"
                    ),
                    .passes(
                        "Byte",
                        at: "Sources/Byte Core/ByteWitness.swift",
                        "extension Foo: Binary.Serializable { public static func "
                            + "serialize<Buffer: RangeReplaceableCollection>(_ value: Self, into buffer: inout Buffer) "
                            + "where Buffer.Element == Byte {} }"
                    ),
                    .passes(
                        "outside context",
                        at: "Sources/Byte Core/OutsideWitness.swift",
                        "extension Array { public static func serialize<Buffer: RangeReplaceableCollection>"
                            + "(_ value: Self, into buffer: inout Buffer) where Buffer.Element == UInt8 {} }"
                    ),
                ]
            )
        }
    }
#endif
