#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `uint8 forwarder missing disfavored`: Self {
            Self(
                "uint8 forwarder missing disfavored",
                statement: "function in a byte-domain extension takes a `UInt8` parameter or returns `[UInt8]` without "
                    + "`@_disfavoredOverload`.",
                reason: "The primary path is `Byte`-typed; the `UInt8` forwarder MUST carry `@_disfavoredOverload` so the "
                    + "stdlib-interop bridge does not compete with the Byte primary at overload resolution. Either add "
                    + "`@_disfavoredOverload` or remove the UInt8-typed companion.",
                basis: .judgement("API-BYTE-006"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a function or initializer in an extension of a collection of `Byte` that takes or returns `UInt8`; "
                        + "one with `@_disfavoredOverload` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "Byte domain",
                        at: "Sources/Byte Core/UInt8Forwarder.swift",
                        "extension Array where Element == Byte { public func append(_ value: UInt8) {} }"
                    ),
                    .passes(
                        "annotation",
                        at: "Sources/Byte Core/DisfavoredUInt8Forwarder.swift",
                        "extension Array where Element == Byte { @_disfavoredOverload public func append(_ value: UInt8) {} }"
                    ),
                    .passes(
                        "outside Byte",
                        at: "Sources/Byte Core/UnconstrainedUInt8Forwarder.swift",
                        "extension Array { public func appendRaw(_ value: UInt8) {} }"
                    ),
                ]
            )
        }
    }
#endif
