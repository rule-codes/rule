#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unification typealias`: Self {
            Self(
                "unification typealias",
                statement: "typealias renames a member type to a different local name.",
                reason: "Type unification MUST use the canonical type at all call sites; a typealias bridge adds indirection "
                    + "without domain value.",
                basis: .judgement("API-NAME-004"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "typealiases that name a member type under another name; a witness of a protocol requirement and other bridges "
                        + "the detector admits are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "associated type witness",
                        at: "Sources/Naming Core/Witness.swift",
                        "public protocol Keyed { associatedtype HandlerKey }\n"
                            + "public struct Sample: Keyed {}\n"
                            + "extension Sample { public typealias HandlerKey = Handler.Key }"
                    ),
                    .passes(
                        "witness of a protocol declared elsewhere",
                        at: "Sources/Naming Core/ExternalWitness.swift",
                        "public struct Sample: Witness.Key {}\n"
                            + "extension Sample { public typealias Value = Handler.Key }"
                    ),
                    .breach(
                        "same name without a requirement",
                        at: "Sources/Naming Core/Witness.swift",
                        "public protocol Keyed { associatedtype Other }\n"
                            + "public struct Sample: Keyed {}\n"
                            + "extension Sample { public typealias HandlerKey = Handler.Key }"
                    ),
                    .breach(
                        "different leaf",
                        at: "Sources/Naming Core/DifferentLeaf.swift",
                        "public typealias SourceLocation = Text.Location"
                    ),
                    .passes(
                        "same leaf",
                        at: "Sources/Naming Core/SameLeaf.swift",
                        "public typealias Event = Kernel.Event"
                    ),
                    .passes(
                        "case-only leaf",
                        at: "Sources/Naming Core/CaseOnlyLeaf.swift",
                        "public typealias sRGB = IEC_61966.`2`.`1`.SRGB"
                    ),
                    .passes(
                        "quoted case-only leaf",
                        at: "Sources/Naming Core/QuotedCaseOnlyLeaf.swift",
                        "private typealias `event` = Kernel.Event"
                    ),
                    .breach(
                        "different letters",
                        at: "Sources/Naming Core/DifferentLetters.swift",
                        "public typealias sRGB = Color.SRGBA"
                    ),
                    .breach(
                        "different underscore",
                        at: "Sources/Naming Core/DifferentUnderscore.swift",
                        "public typealias SR_GB = Color.SRGB"
                    ),
                    .passes(
                        "private abbreviation",
                        at: "Sources/Naming Core/PrivateAbbreviation.swift",
                        "private typealias Map = Dictionary.Ordered\nfunc f() { typealias Row = Table.Record }"
                    ),
                    .passes(
                        "standard designation",
                        at: "Sources/Naming Core/Designation.swift",
                        "public typealias PDF = ISO.`32000`\ntypealias HTTP = IETF.RFC.`9110`"
                    ),
                    .breach(
                        "nested designation",
                        at: "Sources/Naming Core/NestedDesignation.swift",
                        "extension Sample { public typealias PDF = ISO.`32000` }"
                    ),
                    .passes(
                        "element name",
                        at: "Sources/Naming Core/ElementName.swift",
                        "public typealias linearGradient = SVG.Paint.Gradient.Linear\npublic typealias g = SVG.Document.Group"
                    ),
                    .breach(
                        "unlisted compound",
                        at: "Sources/Naming Core/UnlistedCompound.swift",
                        "public typealias linearRamp = SVG.Paint.Gradient.Linear"
                    ),
                    .breach(
                        "nested element name",
                        at: "Sources/Naming Core/NestedElementName.swift",
                        "extension Sample { public typealias linearGradient = SVG.Paint.Gradient.Linear }"
                    ),
                    .passes(
                        "element name in its markup",
                        at: "Sources/Naming Core/MarkupElementName.swift",
                        "extension SVG { public typealias circle = W3C.SVG.Geometry.Circle }\n"
                            + "extension HTML { public typealias div = HTML.ContentDivision.Element }"
                    ),
                    .passes(
                        "swift bridge",
                        at: "Sources/Naming Core/SwiftBridge.swift",
                        "public typealias Protocol = Swift.Equatable"
                    ),
                ]
            )
        }
    }
#endif
