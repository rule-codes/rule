#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `hoisted protocol alias`: Self {
            Self(
                "hoisted protocol alias",
                statement: "declare the protocol hoisted as `_XProtocol` and expose it as `X.Protocol`; the declaring module "
                    + "conforms through `_XProtocol`, never through the `X.Protocol` path.",
                reason: nil,
                basis: .judgement("API-IMPL-009"),
                fix: nil,
                applies: .always,
                check: .detector(sees: "an extension that conforms a type to that type's own `.Protocol`", repair: .cheap),
                examples: [
                    .breach(
                        "self conformance",
                        at: "Sources/Structure Core/Located.swift",
                        "extension Parser.Error.Located: Parser.Error.Located.Protocol {}"
                    ),
                    .passes(
                        "hoisted name",
                        at: "Sources/Structure Core/Located.swift",
                        "extension Parser.Error.Located: _LocatedErrorProtocol {}"
                    ),
                    .passes(
                        "consumer conformance",
                        at: "Sources/Structure Core/MyError.swift",
                        "extension MyError: Parser.Error.Located.Protocol {}"
                    ),
                ]
            )
        }
    }
#endif
