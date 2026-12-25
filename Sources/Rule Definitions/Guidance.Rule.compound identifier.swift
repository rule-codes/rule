#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `compound identifier`: Self {
            let reason =
                "Not reported: a lone compound property, a property whose only family is `not` or a boolean sibling, a brand's "
                + "own spelling (`wordPress`), a witness of a protocol requirement, a requirement that a type the package does not declare "
                + "(`CKContainer`) meets with a member of its own, a function in an extension of a `Swift` type "
                + "that has the name of a standard library member, a function of that name on a type that conforms to a protocol "
                + "of the standard library or of Swift Concurrency that has requirements of its own, a name that spells a string "
                + "literal of its own body (a standard's term, such as `viewBox` for \"viewBox\" or `rowNumber` for "
                + "\"row_number\"), the names in `namingCompoundSwiftNativeIdiomCitations` in this rule's source, the "
                + "`@resultBuilder` methods, `wrappedValue` and `projectedValue` of a `@propertyWrapper` type or of a type with "
                + "`init(wrappedValue:)`, boolean prefixes (`is`/`has`/`should`/`will`/`did`/`can`/`must`), declarations below "
                + "`package` visibility, test scaffolding, and targets the source profile declares as encoding an external "
                + "standard."
                + " Where the name must stay for a reason the rule cannot see (one overload shared across packages, a name fixed "
                + "by a cited outside source), suppress that one site with `// swift-linter:disable:next compound identifier` "
                + "and a `// REASON:`."
            return Self(
                "compound identifier",
                statement: "the name of a public function is one word, and properties that share a word are grouped under it.",
                reason: reason,
                basis: .judgement("API-NAME-002"),
                fix: nil,
                cases: [
                    .init(
                        "function",
                        "function `‹name›` has a compound name. Move the words after the first into an argument label or a nested "
                            + "accessor: `parse(whole:)` not `parseWhole(_:)`, `remove(from: .front)` not `removeFront()`, `walk.files()` "
                            + "not `walkFiles()`. \(reason)"
                    ),
                    .init(
                        "leading",
                        "property `‹name›` shares its leading word `‹word›` with `‹sibling›` of the same type. Group the family under "
                            + "that word: a nested accessor (`rejection.first`, `rejection.second` not `rejectFirst`, `rejectSecond`) or "
                            + "one member with an argument. \(reason)"
                    ),
                    .init(
                        "trailing",
                        "property `‹name›` shares its trailing word `‹word›` with `‹sibling›` of the same type. Group the family under "
                            + "that word: a nested accessor (`failure.first`, `failure.second` not `firstFailure`, `secondFailure`) or one "
                            + "member with an argument. \(reason)"
                    ),
                    .init("repeats", "property `‹name›` repeats `‹word›`, a word of its type `‹owner›`. Drop the repeated word. \(reason)"),
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the names of public and package functions and properties; local declarations, escaped names, test "
                        + "scaffolding, a `Package.swift` manifest and the names the message lists are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "standard library witness",
                        at: "Sources/Naming Core/Witness.swift",
                        "public enum Mode { case a }\nextension Mode: CaseIterable { public static let allCases: [Mode] = [.a] }\n"
                            + "public actor Worker { public nonisolated var unownedExecutor: UnownedSerialExecutor { "
                            + "e.asUnownedSerialExecutor() } }"
                    ),
                    .breach(
                        "public compound",
                        at: "Sources/Naming Core/Compound.swift",
                        "public func openWrite() {}"
                    ),
                    .passes(
                        "single token",
                        at: "Sources/Naming Core/SingleToken.swift",
                        "public func open() {}"
                    ),
                    .passes(
                        "dependency key witness",
                        at: "Sources/Naming Core/Balance.swift",
                        "extension Balance: @retroactive Dependency.Key { public static var liveValue: Client { .live }; "
                            + "public static let testValue: Client = liveValue }"
                    ),
                    .breach(
                        "dependency key name without conformance",
                        at: "Sources/Naming Core/Balance.swift",
                        count: 2,
                        "extension Balance { public static var liveValue: Client { .live }; public static var testValue: Client { .live } }"
                    ),
                    .passes(
                        "transferable witness",
                        at: "Sources/Naming Core/Note.swift",
                        "extension Note: Transferable { public static var transferRepresentation: some TransferRepresentation { "
                            + "CodableRepresentation(contentType: .json) } }"
                    ),
                    .breach(
                        "transferable name without conformance",
                        at: "Sources/Naming Core/Note.swift",
                        count: 2,
                        "extension Note { public static var transferRepresentation: Int { 0 }; public static var transferSize: Int { 0 } }"
                    ),
                    .passes(
                        "conformance extension witness",
                        at: "Sources/Naming Core/Ratio.swift",
                        "extension Ratio: FloatingPoint { public static var ulpOfOne: Ratio { .one } }"
                    ),
                    .breach(
                        "marker conformance extension",
                        at: "Sources/Naming Core/Ratio.swift",
                        count: 2,
                        "extension Ratio: Sendable { public static var ulpOfOne: Ratio { .one }; public static var ulpOfTwo: Ratio { .one } }"
                    ),
                    .breach(
                        "package protocol requirement",
                        at: "Sources/Naming Core/Layout.swift",
                        count: 2,
                        "public protocol Layout { static var maxExponent: Int { get }; static var maxMantissa: Int { get } }\n"
                            + "public struct Wide {}\nextension Wide: Layout {}\n"
                            + "extension Wide { public static var maxExponent: Int { 6 } }"
                    ),
                    .passes(
                        "lone property",
                        at: "Sources/Naming Core/Shape.swift",
                        "public struct Shape { public var boundingBox: Int { 0 } }"
                    ),
                    .breach(
                        "property family",
                        at: "Sources/Naming Core/Cursor.swift",
                        count: 2,
                        "public struct Cursor { public var readerIndex: Int { 0 }; public var writerIndex: Int { 0 } }"
                    ),
                    .breach(
                        "property repeats its type",
                        at: "Sources/Naming Core/Plist.swift",
                        "public struct Plist { public var plistString: Int { 0 } }"
                    ),
                    .passes(
                        "standard library name on a Swift type",
                        at: "Sources/Naming Core/Swift.Collection.swift",
                        "extension Swift::Collection { public func dropFirst(_ count: Cardinal) -> SubSequence { fatalError() } }"
                    ),
                    .breach(
                        "standard library name on a package type",
                        at: "Sources/Naming Core/Ring.swift",
                        "extension Ring { public func dropFirst(_ count: Cardinal) {} }"
                    ),
                    .passes(
                        "standard library term on a conforming type",
                        at: "Sources/Naming Core/Pool.swift",
                        "public final class Pool: TaskExecutor { public func checkIsolated() {} }"
                    ),
                    .breach(
                        "standard library term on a type that conforms to nothing",
                        at: "Sources/Naming Core/Pool.swift",
                        "public final class Pool: Sendable { public func checkIsolated() {} }"
                    ),
                    .passes(
                        "property wrapper members",
                        at: "Sources/Naming Core/Box.swift",
                        "@propertyWrapper public struct Box<Value> { public var wrappedValue: Value; "
                            + "public var projectedValue: Box { self } }"
                    ),
                    .passes(
                        "wrapper members of a type made as a wrapper",
                        at: "Sources/Naming Core/Value.Tracked.swift",
                        "extension Value { public struct Tracked<Wrapped> { public init(wrappedValue: Wrapped) {} } }\n"
                            + "extension Value.Tracked { public var wrappedValue: Wrapped { fatalError() }; "
                            + "public var projectedValue: Self { self } }"
                    ),
                    .breach(
                        "wrapper member names outside a property wrapper",
                        at: "Sources/Naming Core/Box.swift",
                        count: 2,
                        "public struct Box<Value> { public var wrappedValue: Value; public var projectedValue: Box { self } }"
                    ),
                    .passes(
                        "spells a literal of its body",
                        at: "Sources/Naming Core/View.swift",
                        "extension View { public func viewBox(_ value: Box?) -> Self { attribute(\"viewBox\", value) } }\n"
                            + "extension Window { public static func rowNumber() -> Function { Function(\"row_number\") } }\n"
                            + "extension Selector { public static var nthLastChild: Selector { Selector(\":nth-last-child(\") } }"
                    ),
                    .passes(
                        "brand spelling",
                        at: "Sources/Naming Core/Source.swift",
                        "extension Source { public static func wordPress(_ profile: Profile) -> Source { fatalError() } }"
                    ),
                    .breach(
                        "brand spelling with a further word",
                        at: "Sources/Naming Core/Source.swift",
                        "extension Source { public static func wordPressClient(_ profile: Profile) -> Source { fatalError() } }"
                    ),
                    .passes(
                        "negation names no family",
                        at: "Sources/Naming Core/Code.swift",
                        "extension Code { public static var notFound: Code { .a }; public static var notSupported: Code { .b } }"
                    ),
                    .passes(
                        "boolean sibling names no family",
                        at: "Sources/Naming Core/Check.swift",
                        "public struct Check { public var isRoleAddress: Bool; public var rootAddress: Int }"
                    ),
                    .passes(
                        "requirement of the call-level interface",
                        at: "Sources/Naming Core/Counting.swift",
                        "public struct Counting<Base: ISO.`9075`.Database>: ISO.`9075`.Database {}\n"
                            + "extension Counting { public func withRollback(_ body: () -> Void) {} }"
                    ),
                    .breach(
                        "call-level interface name without conformance",
                        at: "Sources/Naming Core/Counting.swift",
                        "public struct Counting {}\nextension Counting { public func withRollback(_ body: () -> Void) {} }"
                    ),
                    .breach(
                        "literal in prose",
                        at: "Sources/Naming Core/Open.swift",
                        "public func openWrite() { log(\"open write failed\") }"
                    ),
                    .passes(
                        "boolean prefix",
                        at: "Sources/Naming Core/BooleanPrefix.swift",
                        "public var isEmpty: Bool { false }"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "public func openWrite() {}"
                    ),
                ]
            )
        }
    }
#endif
