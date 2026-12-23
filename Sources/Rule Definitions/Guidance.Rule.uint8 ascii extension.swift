#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `uint8 ascii extension`: Self {
            Self(
                "uint8 ascii extension",
                statement: "`extension UInt8` declares members under the `.ascii` namespace (or extends `UInt8.ASCII` directly).",
                reason: "The `UInt8+ASCII.swift` wrapper is phased out in Wave 4 of the broader L2/L3 byte-typing arc. "
                    + "Migrate consumers to `ASCII.Code` substrate (e.g., `ASCII.Code.lf` instead of `UInt8.ascii.lf`).",
                basis: .judgement("API-BYTE-005"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an extension of `UInt8.ASCII`, or an extension of `UInt8` that declares a value or function named "
                        + "`ascii` or a type named `ASCII`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "UInt8 namespace",
                        at: "Sources/Byte Core/UInt8ASCII.swift",
                        "extension UInt8 { static var ascii: Self { 0 } }"
                    ),
                    .passes(
                        "ASCII Code",
                        at: "Sources/Byte Core/ASCIICode.swift",
                        "extension ASCII.Code { static let lf: ASCII.Code = 0x0A }"
                    ),
                    .passes(
                        "unrelated member",
                        at: "Sources/Byte Core/UInt8Zero.swift",
                        "extension UInt8 { static var zero: Self { 0 } }"
                    ),
                ]
            )
        }
    }
#endif
