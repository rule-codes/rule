#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `stdlib forwarder outside sli`: Self {
            Self(
                "stdlib forwarder outside sli",
                statement: "declaration extends a stdlib type (Array, ContiguousArray, ArraySlice, Span, UnsafeBufferPointer, "
                    + "…), carries `@_disfavoredOverload`, and references `UInt8` in its surface, but lives in a "
                    + "byte-domain primary module.",
                reason: "Stdlib-interop UInt8 forwarders MUST live in the package's `* Standard Library Integration` target "
                    + "(the forwarder delegates to the `[Byte]`-typed primary via `.lazy.map(Byte.init)` or "
                    + "`[Byte](uint8s)`). Move this declaration to a sibling target named `<Package> Standard Library "
                    + "Integration`. (Extensions on rule.codes types with UInt8-accepting `@_disfavoredOverload` "
                    + "convenience inits/methods are legitimate primary-module surface and do NOT fire this rule.)",
                basis: .judgement("API-BYTE-007"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a function or initializer with `@_disfavoredOverload` in an extension of a stdlib type that names "
                        + "`UInt8`; a `* Standard Library Integration` target is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "primary Array",
                        at: "Sources/Binary Core/Forwarder.swift",
                        "extension Array where Element == UInt8 { @_disfavoredOverload public func append(_ value: UInt8) {} }"
                    ),
                    .passes(
                        "integration Array",
                        at: "Sources/Binary Standard Library Integration/Forwarder.swift",
                        "extension Array where Element == UInt8 { @_disfavoredOverload public func append(_ value: UInt8) {} }"
                    ),
                    .passes(
                        "rule.codes type",
                        at: "Sources/Binary Core/ByteInputForwarder.swift",
                        "extension ArraySlice<Byte> { @_disfavoredOverload public func append(_ value: UInt8) {} }"
                    ),
                ]
            )
        }
    }
#endif
