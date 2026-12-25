#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `fleet word`: Self {
            .`fleet word`(standards: false)
        }

        public static var `fleet word of a standards package`: Self {
            .`fleet word`(standards: true)
        }

        public static func `fleet word`(standards: Bool) -> Self {
            var examples: [Example] = []
            if standards {
                let values: String =
                    "extension W3C.CSS {\n  public enum TextTransform { case uppercase, lowercase }\n"
                    + "  public enum TextWrap { case pretty }\n  public enum MathStyle { case compact }\n}"
                examples = [
                    .passes("a standard's own value names", at: "Sources/W3C CSS Text/W3C.CSS.TextTransform.swift", values),
                    .breach(
                        "a standard's keyword outside an enum case",
                        at: "Sources/W3C CSS Text/W3C.CSS.TextTransform.swift",
                        "extension W3C.CSS {\n  public func transform(uppercase text: Text) {}\n}"
                    ),
                    .passes(
                        "a standard's keyword outside an enum case with its source",
                        at: "Sources/W3C CSS Text/W3C.CSS.TextTransform.swift",
                        "extension W3C.CSS {\n  // SOURCE: CSS Text Module Level 3, 2.1 text-transform\n"
                            + "  public func transform(uppercase text: Text) {}\n}"
                    ),
                    .breach(
                        "a standards package's members",
                        at: "Sources/W3C CSS/W3C.CSS.swift",
                        "extension W3C.CSS {\n  public func render(prettyPrinted: Bool) {}\n}"
                    ),
                ]
            }
            let replaced: String =
                "extension Deque {\n  public mutating func pushBack(_ element: Element) {}\n"
                + "  public func reserveCapacity(_ count: Int) {}\n"
                + "  public func render(prettyPrinted: Bool) {}\n}\nenum Verdict { case allow, deny }"
            let fleets: String =
                "extension Deque {\n  public mutating func push(_ element: Element, to position: Position) {}\n"
                + "  public mutating func reserve(minimum count: Cardinal) {}\n"
                + "  func render(layout: Layout, quiet: Bool) {}\n}\nenum Verdict { case allowed, forbidden }"
            let builder: String =
                "@resultBuilder\npublic enum All {\n  public static func buildPartialBlock(first: Bool) -> Bool { first }\n"
                + "  public static func buildPartialBlock(accumulated: Bool, next: Bool) -> Bool { accumulated && next }\n"
                + "  public static func buildEither(second: Bool) -> Bool { second }\n}"
            let conflict = "  public static func insert(onConflict target: Target) {}\n"
            let clause = "// SOURCE: PostgreSQL 17, INSERT, ON CONFLICT clause\n"
            let onType: String =
                clause + "extension SQL.Table {\n" + conflict
                + "  public static func upsert(onConflict target: Target) {}\n}"
            examples += [
                .breach("replaced words", at: "Sources/Deque/Deque+push.swift", count: standards ? 3 : 5, replaced),
                .passes("the fleet's words", at: "Sources/Deque/Deque+push.swift", fleets),
                .passes("result builder methods", at: "Sources/All/All.swift", builder),
                .passes(
                    "a perimeter is a length",
                    at: "Sources/Polygon/Polygon.swift",
                    "extension Polygon {\n  public var perimeter: Perimeter { .zero }\n}"
                ),
                .breach(
                    "a rim is a boundary",
                    at: "Sources/Polygon/Polygon.swift",
                    "extension Polygon {\n  public var rim: Polyline { "
                        + ".init() }\n}"
                ),
                .breach("a label without its source", at: "Sources/SQL/Insert.swift", "extension SQL.Table {\n" + conflict + "}"),
                .passes("a label with its source", at: "Sources/SQL/Insert.swift", "extension SQL.Table {\n  " + clause + conflict + "}"),
                .passes("a source on the type", at: "Sources/SQL/Insert.swift", onType),
                .breach("an empty source", at: "Sources/SQL/Insert.swift", count: 2, "extension SQL.Table {\n  // SOURCE:\n" + conflict + "}"),
                .outside("in a generated file", at: "Sources/Vendor/Generated/Vendor.Types.1.swift", "extension SQL.Table {\n" + conflict + "}"),
                .outside("in tests", at: "Tests/Deque Tests/Deque Tests.swift", "func pushBack() {}"),
            ]
            return Self(
                "fleet word",
                statement: "one thing has one word across the fleet (`rule codes words`).",
                reason: "Where an outside document fixes the word, name it on the declaration or its type: "
                    + "`// SOURCE: <document>, <section>`.",
                basis: .judgement("I10"),
                fix: nil,
                cases: [
                    .init(
                        "replaced word",
                        "one thing has one word across the fleet (`rule codes words`). ‹meaning›: ‹word›. `‹name›` is the word it "
                            + "replaces; rename it, or, where an outside document fixes the word, name it on the declaration or its type: "
                            + "`// SOURCE: <document>, <section>`."
                    ),
                    .init(
                        "empty source",
                        "this `// SOURCE:` names no document, so it admits no word. Name the document and section that fix the word, or "
                            + "remove the comment."
                    ),
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the names of functions, properties, labels, parameter types and enum cases, and each `// SOURCE:` comment; tests, "
                        + "result builder methods and names under a named source are passed over, and in a standards package enum cases; so is a file under a folder named Generated",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
