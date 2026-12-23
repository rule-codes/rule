#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `phantom generic error in typed throws`: Self {
            Self(
                "phantom generic error in typed throws",
                statement: "error type is nested in a generic type but never uses its parameter — an accidentally-generic `@error` "
                    + "SIL result that can trip `FunctionSignatureOpts` under `-O -enable-default-cmo` (`SILArgument.cpp:40`, "
                    + "swiftlang/swift#89617), aborting release builds of this package AND of every consumer.",
                reason: "Hoist the enum to non-generic module scope (`__<Domain>Error`) and keep a `public typealias Error` on "
                    + "the generic type so the old spelling still resolves — behaviour-preserving, since the cases never used "
                    + "the parameter. This shape is necessary but NOT sufficient for the crash (it also needs an eliminable "
                    + "argument, which is invisible here): confirm with a release build rather than assuming either way.",
                basis: .judgement("API-ERR-009"),
                fix: nil,
                cases: [
                    .init(
                        "declaration",
                        "error type is nested in a generic type but never uses its parameter — an accidentally-generic `@error` SIL "
                            + "result that can trip `FunctionSignatureOpts` under `-O -enable-default-cmo` (`SILArgument.cpp:40`, "
                            + "swiftlang/swift#89617), aborting release builds of this package AND of every consumer. Hoist the enum to "
                            + "non-generic module scope (`__<Domain>Error`) and keep a `public typealias Error` on the generic type so the "
                            + "old spelling still resolves — behaviour-preserving, since the cases never used the parameter. This shape is "
                            + "necessary but NOT sufficient for the crash (it also needs an eliminable argument, which is invisible here): "
                            + "confirm with a release build rather than assuming either way."
                    ),
                    .init(
                        "use site",
                        "typed-throws position names an error type spelled with the enclosing type's generic arguments "
                            + "(`Owner<Param>.Error`). If the error enum is NOT yet hoisted, this is the `FunctionSignatureOpts` "
                            + "release-build ICE shape (`SILArgument.cpp:40`, swiftlang/swift#89617): hoist the enum to non-generic module "
                            + "scope and keep a `public typealias Error` for the old spelling. If it IS already hoisted, the type is fine "
                            + "and only the spelling is stale — name the hoisted type directly (`typealias Failure = __<Domain>Error`) so "
                            + "the signature no longer reads as parameterised. Either way, confirm with a release build rather than "
                            + "assuming: this shape is necessary but not sufficient for the crash."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "an `Error` or `Failure` enum in a generic type that uses none of its parameters, and a `Failure` alias "
                        + "or `throws` that names one with those parameters; one finding per owner",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "declaration site",
                        at: "Sources/Throws Consumer/PhantomErrorDeclaration.swift",
                        "public struct Parser<Input> { "
                            + "public enum Error: Swift.Error { case invalid } }"
                    ),
                    .breach(
                        "use site",
                        at: "Sources/Throws Consumer/PhantomErrorUse.swift",
                        "public struct Parser<Input> { "
                            + "public typealias Failure = Parser<Input>.Error }"
                    ),
                    .passes(
                        "substantive parameter",
                        at: "Sources/Throws Consumer/GenericErrorDeclaration.swift",
                        "public struct Parser<Input> { "
                            + "public enum Error: Swift.Error { case invalid(Input) } }"
                    ),
                    .passes(
                        "nongeneric owner",
                        at: "Sources/Throws Consumer/NongenericErrorDeclaration.swift",
                        "public struct Parser { public enum Error: Swift.Error { case invalid } }"
                    ),
                ]
            )
        }
    }
#endif
