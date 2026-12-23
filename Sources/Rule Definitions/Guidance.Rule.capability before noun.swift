#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `capability before noun`: Self {
            .`capability before noun`(package: "swift-radix", ownsFormatter: false)
        }

        public static func `capability before noun`(package name: String, ownsFormatter: Bool) -> Self {
            let root = "/workspace/\(name)"
            let inverted = "extension Formatter {\n    public struct Radix {}\n}"
            let invertedPlace = Lint.Place("\(root)/Sources/Radix/Formatter.Radix.swift")
            return Self(
                "capability before noun",
                statement: "A capability stands once, at the end of the noun chain (`Noun.Capability`).",
                reason: "Only support types (`.Error`, `.Options`, `.Context`) stand beneath the capability.",
                basis: .judgement("ARCH-PHRASE-003"),
                fix: nil,
                cases: [
                    .init(
                        "nested in itself",
                        "`‹full›` nests capability `‹leaf›` inside itself. Capabilities belong once at the end of the noun chain "
                            + "(`Noun.Capability`), with only support types (`.Error`, `.Options`, `.Context`) beneath them."
                    ),
                    .init(
                        "under a capability root",
                        "`‹full›` nests `‹leaf›` under capability root `‹root›`. Invert ownership by extending the noun with the capability "
                            + "at the end (`‹leaf›.‹root›`), keeping only support types beneath the capability."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "each public or package type in a target under Sources/ whose path starts at a capability or repeats one; "
                        + "support types, a root that the package declares or is named for, test support and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    ownsFormatter
                        ? .passes("inverted extension", at: invertedPlace, inverted)
                        : .breach("inverted extension", at: invertedPlace, inverted),
                    .passes(
                        "noun then capability",
                        at: Lint.Place("\(root)/Sources/Radix/Radix.Formatter.swift"),
                        "extension Radix {\n    public struct Formatter {}\n}"
                    ),
                    .passes(
                        "support type under capability",
                        at: Lint.Place("\(root)/Sources/Radix/Formatter.Error.swift"),
                        "extension Formatter {\n    public enum Error: Swift.Error {}\n}"
                    ),
                    .breach(
                        "repeated capability nesting",
                        at: Lint.Place("\(root)/Sources/Radix/Machine.Parser.Parser.swift"),
                        "extension Machine.Parser {\n    public struct Parser {}\n}"
                    ),
                    .outside("tests exempt", at: Lint.Place("\(root)/Tests/Radix Tests/Formatter.Radix.swift"), inverted),
                ]
            )
        }
    }
#endif
