public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `compound identifier` = Lint.Rule(
        id: "compound identifier",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "compound identifier standard library witness",
                source: "public enum Mode { case a }\nextension Mode: CaseIterable { public static let allCases: [Mode] = [.a] }\n"
                    + "public actor Worker { public nonisolated var unownedExecutor: UnownedSerialExecutor { e.asUnownedSerialExecutor() } }",
                path: "Sources/Naming Core/Witness.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier public compound",
                source: "public func openWrite() {}",
                path: "Sources/Naming Core/Compound.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier single token",
                source: "public func open() {}",
                path: "Sources/Naming Core/SingleToken.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier dependency key witness",
                source: "extension Balance: @retroactive Dependency.Key { public static var liveValue: Client { .live }; public static let testValue: Client = liveValue }",
                path: "Sources/Naming Core/Balance.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier dependency key name without conformance",
                source: "extension Balance { public static var liveValue: Client { .live }; public static var testValue: Client { .live } }",
                path: "Sources/Naming Core/Balance.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound identifier transferable witness",
                source: "extension Note: Transferable { public static var transferRepresentation: some TransferRepresentation { "
                    + "CodableRepresentation(contentType: .json) } }",
                path: "Sources/Naming Core/Note.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier transferable name without conformance",
                source: "extension Note { public static var transferRepresentation: Int { 0 }; public static var transferSize: Int { 0 } }",
                path: "Sources/Naming Core/Note.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound identifier conformance extension witness",
                source: "extension Ratio: FloatingPoint { public static var ulpOfOne: Ratio { .one } }",
                path: "Sources/Naming Core/Ratio.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier marker conformance extension",
                source: "extension Ratio: Sendable { public static var ulpOfOne: Ratio { .one }; public static var ulpOfTwo: Ratio { .one } }",
                path: "Sources/Naming Core/Ratio.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound identifier package protocol requirement",
                source: "public protocol Layout { static var maxExponent: Int { get }; static var maxMantissa: Int { get } }\n"
                    + "public struct Wide {}\nextension Wide: Layout {}\n"
                    + "extension Wide { public static var maxExponent: Int { 6 } }",
                path: "Sources/Naming Core/Layout.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound identifier lone property",
                source: "public struct Shape { public var boundingBox: Int { 0 } }",
                path: "Sources/Naming Core/Shape.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier property family",
                source: "public struct Cursor { public var readerIndex: Int { 0 }; public var writerIndex: Int { 0 } }",
                path: "Sources/Naming Core/Cursor.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound identifier property repeats its type",
                source: "public struct Plist { public var plistString: Int { 0 } }",
                path: "Sources/Naming Core/Plist.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier standard library name on a Swift type",
                source: "extension Swift::Collection { public func dropFirst(_ count: Cardinal) -> SubSequence { fatalError() } }",
                path: "Sources/Naming Core/Swift.Collection.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier standard library name on a package type",
                source: "extension Ring { public func dropFirst(_ count: Cardinal) {} }",
                path: "Sources/Naming Core/Ring.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier standard library term on a conforming type",
                source: "public final class Pool: TaskExecutor { public func checkIsolated() {} }",
                path: "Sources/Naming Core/Pool.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier standard library term on a type that conforms to nothing",
                source: "public final class Pool: Sendable { public func checkIsolated() {} }",
                path: "Sources/Naming Core/Pool.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier property wrapper members",
                source: "@propertyWrapper public struct Box<Value> { public var wrappedValue: Value; "
                    + "public var projectedValue: Box { self } }",
                path: "Sources/Naming Core/Box.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier wrapper members of a type made as a wrapper",
                source: "extension Value { public struct Tracked<Wrapped> { public init(wrappedValue: Wrapped) {} } }\n"
                    + "extension Value.Tracked { public var wrappedValue: Wrapped { fatalError() }; "
                    + "public var projectedValue: Self { self } }",
                path: "Sources/Naming Core/Value.Tracked.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier wrapper member names outside a property wrapper",
                source: "public struct Box<Value> { public var wrappedValue: Value; public var projectedValue: Box { self } }",
                path: "Sources/Naming Core/Box.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound identifier spells a literal of its body",
                source: "extension View { public func viewBox(_ value: Box?) -> Self { attribute(\"viewBox\", value) } }\n"
                    + "extension Window { public static func rowNumber() -> Function { Function(\"row_number\") } }\n"
                    + "extension Selector { public static var nthLastChild: Selector { Selector(\":nth-last-child(\") } }",
                path: "Sources/Naming Core/View.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier brand spelling",
                source: "extension Source { public static func wordPress(_ profile: Profile) -> Source { fatalError() } }",
                path: "Sources/Naming Core/Source.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier brand spelling with a further word",
                source: "extension Source { public static func wordPressClient(_ profile: Profile) -> Source { fatalError() } }",
                path: "Sources/Naming Core/Source.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier negation names no family",
                source: "extension Code { public static var notFound: Code { .a }; public static var notSupported: Code { .b } }",
                path: "Sources/Naming Core/Code.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier boolean sibling names no family",
                source: "public struct Check { public var isRoleAddress: Bool; public var rootAddress: Int }",
                path: "Sources/Naming Core/Check.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier requirement of the call-level interface",
                source: "public struct Counting<Base: ISO.`9075`.Database>: ISO.`9075`.Database {}\n"
                    + "extension Counting { public func withRollback(_ body: () -> Void) {} }",
                path: "Sources/Naming Core/Counting.swift",
                expectation: .clean
            ),
            .init(
                id: "compound identifier call-level interface name without conformance",
                source: "public struct Counting {}\nextension Counting { public func withRollback(_ body: () -> Void) {} }",
                path: "Sources/Naming Core/Counting.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier literal in prose",
                source: "public func openWrite() { log(\"open write failed\") }",
                path: "Sources/Naming Core/Open.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound identifier boolean prefix",
                source: "public var isEmpty: Bool { false }",
                path: "Sources/Naming Core/BooleanPrefix.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !namingIsPackageManifest(source.file.name.path) else { return [] }
            return NamingCompoundVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                index: source.index,
                tree: source.tree
            ).matches
        }
    )
}

private let namingCompoundNotReported: Swift::String =
    "Not reported: a lone compound property, a property whose only family is `not` or a boolean sibling, a brand's own "
    + "spelling (`wordPress`), a witness of a protocol requirement, a function in an extension "
    + "of a `Swift` type that has the name of a standard library member, a function of that name on a type that conforms to a "
    + "protocol of the standard library or of Swift Concurrency that has requirements of its own, a name that spells a string literal of its "
    + "own body (a standard's term, such as `viewBox` for \"viewBox\" or `rowNumber` for \"row_number\"), the names in "
    + "`namingCompoundSwiftNativeIdiomCitations` in this rule's source, the `@resultBuilder` methods, `wrappedValue` and `projectedValue` of a `@propertyWrapper` type or of a type with `init(wrappedValue:)`, boolean "
    + "prefixes (`is`/`has`/`should`/`will`/`did`/`can`/`must`), declarations below `package` visibility, test "
    + "scaffolding, and targets the source profile declares as encoding an external standard. "
    + "Where the name must stay for a reason the rule cannot see (one overload shared across packages, a name "
    + "fixed by a cited outside source), suppress that one site with "
    + "`// swift-linter:disable:next compound identifier` and a `// REASON:`."

internal func namingCompoundWords(_ text: Swift::Substring) -> [Swift::String] {
    var words: [Swift::String] = []
    var current = ""
    var previousLower = false
    for character in text {
        if !(character.isLetter || character.isNumber) {
            if !current.isEmpty { words.append(current) }
            current = ""
            previousLower = false
            continue
        }
        if character.isUppercase, previousLower, !current.isEmpty {
            words.append(current)
            current = ""
        }
        current.append(contentsOf: character.lowercased())
        previousLower = character.isLowercase || character.isNumber
    }
    if !current.isEmpty { words.append(current) }
    return words
}

internal func namingCompoundSpellsLiteral(_ name: Swift::String, in node: Syntax) -> Swift::Bool {
    let wanted = namingCompoundWords(Swift::Substring(name))
    guard wanted.count > 1 else { return false }
    for token in node.tokens(viewMode: .sourceAccurate) {
        guard case .stringSegment(let text) = token.tokenKind else { continue }
        for piece in text.split(whereSeparator: { $0.isWhitespace }) {
            let words = namingCompoundWords(piece)
            guard words.count >= wanted.count else { continue }
            for start in 0...(words.count - wanted.count) where Swift::Array(words[start..<start + wanted.count]) == wanted {
                return true
            }
        }
    }
    return false
}

private enum NamingCompoundReason {
    case function(Swift::String)
    case leading(Swift::String, word: Swift::String, sibling: Swift::String)
    case trailing(Swift::String, word: Swift::String, sibling: Swift::String)
    case repeats(Swift::String, word: Swift::String, owner: Swift::String)
}

private let namingCompoundBooleanPrefixes: [Swift::String] = [
    "is", "has", "should", "will", "did", "can", "must",
]

private let namingCompoundSwiftNativeIdiomCitations: [Swift::String: Swift::String] = [
    "rawValue": "Swift.RawRepresentable.rawValue",
    "customMirror": "Swift.CustomReflectable.customMirror",
    "description": "Swift.CustomStringConvertible.description",
    "debugDescription": "Swift.CustomDebugStringConvertible.debugDescription",
    "hashValue": "Swift.Hashable.hashValue (deprecated but still applies)",
    "bitPattern": "Swift.UInt32.bitPattern / Swift.UInt64.bitPattern",
    "startIndex": "Swift.Collection.startIndex",
    "endIndex": "Swift.Collection.endIndex",
    "flatMap": "Swift.Optional.flatMap — canonical monadic-bind name",
    "compactMap": "Swift.Sequence.compactMap(_:) / Swift.Optional.compactMap(_:)",
    "forEach": "Swift.Sequence.forEach(_:)",
    "allSatisfy": "Swift.Sequence.allSatisfy(_:)",
    "withUnsafeBufferPointer":
        "Swift.Array.withUnsafeBufferPointer / Swift.Span.withUnsafeBufferPointer",
    "withUnsafeMutableBufferPointer":
        "Swift.Array.withUnsafeMutableBufferPointer / Swift.MutableSpan.withUnsafeMutableBufferPointer",
    "withContiguousStorageIfAvailable": "Swift.Sequence.withContiguousStorageIfAvailable",
    "withUnsafeMutablePointerToElements": "Swift.ManagedBuffer.withUnsafeMutablePointerToElements",
    "withUnsafeMutablePointerToHeader": "Swift.ManagedBuffer.withUnsafeMutablePointerToHeader",
    "withUnsafeMutablePointers": "Swift.ManagedBuffer.withUnsafeMutablePointers",
    "withCheckedContinuation": "Swift._Concurrency.withCheckedContinuation",
    "withTaskCancellationHandler": "Swift._Concurrency.withTaskCancellationHandler",
    "withUnsafeContinuation": "Swift._Concurrency.withUnsafeContinuation",
    "withUnsafePointer": "Swift.withUnsafePointer(to:_:)",
    "withUnsafeMutablePointer": "Swift.withUnsafeMutablePointer(to:_:)",
    "withUnsafeBytes": "Swift.withUnsafeBytes(of:_:)",
    "withUnsafeMutableBytes": "Swift.withUnsafeMutableBytes(of:_:)",
    "withUnsafeTemporaryAllocation": "Swift.withUnsafeTemporaryAllocation(byteCount:alignment:_:)",
    "withLock": "Synchronization.Mutex.withLock(_:) (SE-0433)",
    "mapError": "Swift.Result.mapError(_:)",
    "flatMapError": "Swift.Result.flatMapError(_:)",
    "mapKeys": "Swift.Dictionary.mapValues(_:) precedent (rule.codes counterpart)",
    "compactMapKeys": "Swift.Dictionary.compactMapValues(_:) precedent (rule.codes counterpart)",
    "uniqued": "swift-algorithms.uniqued() — Sequence/Collection deduplication",
    "span": "SE-0517 Span / MutableSpan — Swift.Array.span (canonical span getter)",
    "mutableSpan":
        "SE-0517 Span / MutableSpan — Swift.Array.mutableSpan (canonical mutable-span getter)",
    "withSpan": "SE-0517 Span scoped-access counterpart to the allowlisted `span` getter",
    "withMutableSpan":
        "SE-0517 MutableSpan scoped-access counterpart to the allowlisted `mutableSpan` getter",
    "removeAll": "Swift.Array.removeAll(keepingCapacity:)",
    "reserveCapacity": "Swift.Array.reserveCapacity(_:)",
    "withElement":
        "stdlib withX scoped-borrow family — 8 declaring packages across the fleet",
    "freeCapacity": "L1 container-family vocabulary — 4 declaring packages across the fleet",
    "callAsFunction": "SE-0253 — compiler-recognised callable-as-function informal protocol",
    "swapAt": "Swift.MutableCollection.swapAt(_:_:)",
    "storeBytes": "Swift.UnsafeMutableRawPointer.storeBytes(of:toByteOffset:as:)",
    "moveInitialize": "Swift.UnsafeMutablePointer.moveInitialize(from:count:)",
    "quotientAndRemainder": "Swift.BinaryInteger.quotientAndRemainder(dividingBy:)",
    "underestimatedCount": "Swift.Sequence.underestimatedCount",
]

private let namingCompoundProtocolWitnessMethodCitations: [Swift::String: (citation: Swift::String, conformanceGated: Swift::Bool)] = [
    "encodeAtomicRepresentation": (
        "Swift.AtomicRepresentable.encodeAtomicRepresentation(_:)", true
    ),
    "decodeAtomicRepresentation": (
        "Swift.AtomicRepresentable.decodeAtomicRepresentation(_:)", true
    ),
    "makeIterator": ("Swift.Sequence.makeIterator()", true),
    "makeAsyncIterator": ("Swift.AsyncSequence.makeAsyncIterator()", false),
    "allCases": ("Swift.CaseIterable.allCases", false),
    "appendInterpolation": ("Swift.StringInterpolationProtocol.appendInterpolation", false),
    "appendLiteral": ("Swift.StringInterpolationProtocol.appendLiteral(_:)", false),
    "unownedExecutor": ("Swift.Actor.unownedExecutor", false),
    "asUnownedSerialExecutor": ("Swift.SerialExecutor.asUnownedSerialExecutor()", false),
    "asUnownedTaskExecutor": ("Swift.TaskExecutor.asUnownedTaskExecutor()", false),
    "customDumpMirror": ("CustomDump.CustomDumpReflectable.customDumpMirror", false),
    "customDumpDescription": ("CustomDump.CustomDumpStringConvertible.customDumpDescription", false),
    "errorDescription": ("Foundation.LocalizedError.errorDescription", false),
    "failureReason": ("Foundation.LocalizedError.failureReason", false),
    "recoverySuggestion": ("Foundation.LocalizedError.recoverySuggestion", false),
    "underestimatedCount": ("Swift.Sequence.underestimatedCount", false),
    "popLast": ("Swift.RangeReplaceableCollection.popLast() — drop-in stdlib vocabulary", true),
    "removeValue": ("Swift.Dictionary.removeValue(forKey:) — drop-in stdlib vocabulary", true),
    "removeFirst": ("Swift.RangeReplaceableCollection.removeFirst() — drop-in stdlib vocabulary", true),
    "liveValue": ("Dependency.Key.liveValue (swift-dependency)", true),
    "testValue": ("Dependency.Key.testValue (swift-dependency)", true),
    "previewValue": ("Dependency.Key.previewValue (swift-dependency)", true),
    "transferRepresentation": ("CoreTransferable.Transferable.transferRepresentation", true),
    "displayName": ("Identity.OAuth.Provider.displayName", true),
    "requiresTokenStorage": ("Identity.OAuth.Provider.requiresTokenStorage", true),
    "supportsRefresh": ("Identity.OAuth.Provider.supportsRefresh", true),
    "authorizationURL": ("Identity.OAuth.Provider.authorizationURL(state:redirectURI:)", false),
    "exchangeCode": ("Identity.OAuth.Provider.exchangeCode(_:redirectURI:)", false),
    "getUserInfo": ("Identity.OAuth.Provider.getUserInfo(accessToken:)", false),
    "refreshToken": ("Identity.OAuth.Provider.refreshToken(_:)", false),
    "nextSpan":
        (
            "Sequence.Iterator.`Protocol`.nextSpan(maximumCount:) — rule.codes span-based iterator primitive aligned with Swift.IteratorProtocol vocabulary",
            true
        ),
    "removeAll":
        (
            "Swift.RangeReplaceableCollection.removeAll() / Swift.Sequence.removeAll(where:) / Sequence.`Clearable`.removeAll()",
            true
        ),
    "removeLast":
        (
            "Swift.RangeReplaceableCollection.removeLast() / Swift.Array.removeLast() / Collection.Remove.Last.removeLast(_:) — drop-in stdlib replacement vocabulary",
            true
        ),
]

private let namingCompoundDependencyRequirements: [Swift::String: Swift::Set<Swift::String>] = [
    "Connection": ["fetchAll"],
    "Database": ["withRollback"],
]

private let namingCompoundPropertyWrapperMembers: Swift::Set<Swift::String> = ["wrappedValue", "projectedValue"]

private func namingCompoundIsTypeDeclaration(_ node: Syntax) -> Swift::Bool {
    node.is(StructDeclSyntax.self) || node.is(ClassDeclSyntax.self) || node.is(EnumDeclSyntax.self)
        || node.is(ActorDeclSyntax.self) || node.is(ProtocolDeclSyntax.self)
}

private func namingCompoundIsPropertyWrapper(_ node: Syntax, named name: Swift::String?) -> Swift::Bool {
    let declaration: (name: Swift::String, attributes: AttributeListSyntax, members: MemberBlockSyntax)? =
        if let decl = node.as(StructDeclSyntax.self) {
            (decl.name.text, decl.attributes, decl.memberBlock)
        } else if let decl = node.as(ClassDeclSyntax.self) {
            (decl.name.text, decl.attributes, decl.memberBlock)
        } else if let decl = node.as(EnumDeclSyntax.self) {
            (decl.name.text, decl.attributes, decl.memberBlock)
        } else if let decl = node.as(ActorDeclSyntax.self) {
            (decl.name.text, decl.attributes, decl.memberBlock)
        } else {
            nil
        }
    guard let declaration else { return false }
    if let name, declaration.name != name { return false }
    let attributed = declaration.attributes.contains {
        $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "propertyWrapper"
    }
    return attributed || namingCompoundInitializesWrappedValue(declaration.members)
}

private func namingCompoundInitializesWrappedValue(_ members: MemberBlockSyntax) -> Swift::Bool {
    members.members.contains { member in
        member.decl.as(InitializerDeclSyntax.self)?.signature.parameterClause.parameters.first?.firstName.text
            == "wrappedValue"
    }
}

private let namingCompoundUnnamedRequirementProtocols: Swift::Set<Swift::String> = [
    "Sendable", "Equatable", "Hashable", "Comparable", "Codable", "Encodable", "Decodable", "BitwiseCopyable",
    "Copyable", "Escapable", "Error", "Identifiable", "CustomStringConvertible", "CustomDebugStringConvertible",
]

internal struct NamingCompoundVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let index: Lint.Source.Index
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        index: Lint.Source.Index,
        tree: SourceFileSyntax
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.index = index
        Lint.Syntax.walk(in: tree) { node in
            if let function = node.as(FunctionDeclSyntax.self) {
                check(function)
            } else if let variable = node.as(VariableDeclSyntax.self) {
                check(variable)
            }
            return .visitChildren
        }
    }
}

extension NamingCompoundReason {

    var message: Swift::String {
        let finding: Swift::String =
            switch self {
            case .function(let name):
                "function `\(name)` has a compound name. Move the words after the first into an argument label "
                    + "or a nested accessor: `parse(whole:)` not `parseWhole(_:)`, `remove(from: .front)` not "
                    + "`removeFront()`, `walk.files()` not `walkFiles()`. "

            case .leading(let name, let word, let sibling):
                "property `\(name)` shares its leading word `\(word)` with `\(sibling)` of the same type. Group the "
                    + "family under that word: a nested accessor (`rejection.first`, `rejection.second` not "
                    + "`rejectFirst`, `rejectSecond`) or one member with an argument. "

            case .trailing(let name, let word, let sibling):
                "property `\(name)` shares its trailing word `\(word)` with `\(sibling)` of the same type. Group the "
                    + "family under that word: a nested accessor (`failure.first`, `failure.second` not "
                    + "`firstFailure`, `secondFailure`) or one member with an argument. "

            case .repeats(let name, let word, let owner):
                "property `\(name)` repeats `\(word)`, a word of its type `\(owner)`. Drop the repeated word. "
            }
        return "[compound identifier] [API-NAME-002]: " + finding + namingCompoundNotReported
    }
}

extension NamingCompoundVisitor {

    private func isWitness(_ name: Swift::String, _ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let decl = candidate.as(ExtensionDeclSyntax.self) {
                let conformances = Naming.Visitor.inheritanceLeaves(decl.inheritanceClause)
                if conformances.contains(where: { !namingCompoundUnnamedRequirementProtocols.contains($0) }) {
                    return true
                }
                return witnesses(name, on: decl.extendedType.trimmedDescription)
            }
            let owner: Swift::String? =
                if let decl = candidate.as(StructDeclSyntax.self) {
                    decl.name.text
                } else if let decl = candidate.as(EnumDeclSyntax.self) {
                    decl.name.text
                } else if let decl = candidate.as(ClassDeclSyntax.self) {
                    decl.name.text
                } else if let decl = candidate.as(ActorDeclSyntax.self) {
                    decl.name.text
                } else {
                    nil
                }
            if let owner { return witnesses(name, on: owner) }
            if candidate.is(ProtocolDeclSyntax.self) { return false }
            current = candidate.parent
        }
        return false
    }

    private func witnesses(_ name: Swift::String, on type: Swift::String) -> Swift::Bool {
        index.witnesses(requirement: name, on: type)
            || index.protocols(reachableFrom: type).contains {
                namingCompoundDependencyRequirements[$0]?.contains(name) ?? false
            }
    }

    private mutating func check(_ node: FunctionDeclSyntax) {
        let visibility = Lint.Visibility.effective(of: Syntax(node))
        guard visibility == .public || visibility == .package else {
            return
        }
        if isInsideFunctionLikeContext(Syntax(node)) {
            return
        }
        if Naming.isBackticked(node.name) {
            return
        }
        if Naming.isTestScaffolding(Syntax(node), attributes: node.attributes) {
            return
        }
        let name = node.name.text
        if name == "visitPost",
            node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.override) })
        {
            return
        }
        guard isCompoundIdentifier(name) else {
            return
        }
        if Naming.Build.methods.contains(name) {
            return
        }
        if let entry = namingCompoundProtocolWitnessMethodCitations[name] {
            if !entry.conformanceGated {
                return
            }
            let conformances = Naming.conformances(Syntax(node))
            if !conformances.isEmpty {
                return
            }
        }
        if isWitness(name, Syntax(node)) {
            return
        }
        if Naming.Standard.functions.contains(name), extendsSwiftType(Syntax(node)) || conformsToStandard(Syntax(node)) {
            return
        }
        if let body = node.body, namingCompoundSpellsLiteral(name, in: Syntax(body)) {
            return
        }
        emit(.function(name), at: node.name.positionAfterSkippingLeadingTrivia)
    }

    private mutating func check(_ node: VariableDeclSyntax) {
        let visibility = Lint.Visibility.effective(of: Syntax(node))
        guard visibility == .public || visibility == .package else {
            return
        }
        if isInsideFunctionLikeContext(Syntax(node)) {
            return
        }
        if Naming.isTestScaffolding(Syntax(node), attributes: node.attributes) {
            return
        }
        for binding in node.bindings {
            guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else {
                continue
            }
            if Naming.isBackticked(pattern.identifier) {
                continue
            }
            let name = pattern.identifier.text
            guard isCompoundIdentifier(name) else {
                continue
            }
            if let entry = namingCompoundProtocolWitnessMethodCitations[name] {
                if !entry.conformanceGated {
                    continue
                }
                if !Naming.conformances(Syntax(node)).isEmpty {
                    continue
                }
            }
            if isWitness(name, Syntax(node)) {
                continue
            }
            if namingCompoundPropertyWrapperMembers.contains(name), isInsidePropertyWrapper(Syntax(node)) {
                continue
            }
            if let accessors = binding.accessorBlock, namingCompoundSpellsLiteral(name, in: Syntax(accessors)) {
                continue
            }
            if let initializer = binding.initializer, namingCompoundSpellsLiteral(name, in: Syntax(initializer)) {
                continue
            }
            guard let reason = family(of: name, Syntax(node)) else {
                continue
            }
            emit(reason, at: pattern.identifier.positionAfterSkippingLeadingTrivia)
        }
    }

    private func isInsidePropertyWrapper(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let decl = candidate.as(ExtensionDeclSyntax.self) {
                let extended = decl.extendedType.trimmedDescription
                let name = extended.split(separator: ".").last.map(Swift::String.init) ?? extended
                return candidate.root.tokens(viewMode: .sourceAccurate).contains { token in
                    guard token.text == name, let parent = token.parent else { return false }
                    return namingCompoundIsPropertyWrapper(parent, named: name)
                }
            }
            if namingCompoundIsTypeDeclaration(candidate) {
                return namingCompoundIsPropertyWrapper(candidate, named: nil)
            }
            current = candidate.parent
        }
        return false
    }

    private func conformsToStandard(_ node: Syntax) -> Swift::Bool {
        guard let owner = Lint.Source.Index.owner(of: node) else { return false }
        return index.protocols(reachableFrom: owner).contains {
            Naming.Witness.standard[$0] != nil && !namingCompoundUnnamedRequirementProtocols.contains($0)
        }
    }

    private func extendsSwiftType(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let decl = candidate.as(ExtensionDeclSyntax.self) {
                let type = decl.extendedType.trimmedDescription
                return type.hasPrefix("Swift::") || type.hasPrefix("Swift.")
            }
            current = candidate.parent
        }
        return false
    }

    private func family(of name: Swift::String, _ node: Syntax) -> NamingCompoundReason? {
        guard let owner = Lint.Source.Index.owner(of: node) else { return nil }
        let words = Lint.Syntax.Identifier.words(of: name)
        guard let leading = words.first, let trailing = words.last else { return nil }
        let siblings = index.siblings(of: node, named: name).filter { !hasBooleanPrefix($0) }.sorted().map {
            (name: $0, words: Lint.Syntax.Identifier.words(of: $0))
        }
        if leading != "not", let sibling = siblings.first(where: { $0.words.first == leading }) {
            return .leading(name, word: leading, sibling: sibling.name)
        }
        if let sibling = siblings.first(where: { $0.words.count > 1 && $0.words.last == trailing }) {
            return .trailing(name, word: trailing, sibling: sibling.name)
        }
        let ownerWords = Swift::Set(owner.split(separator: ".").flatMap { Lint.Syntax.Identifier.words(of: Swift::String($0)) })
        if let word = words.first(where: ownerWords.contains) {
            return .repeats(name, word: word, owner: owner)
        }
        return nil
    }

    private func isInsideFunctionLikeContext(_ node: Syntax) -> Bool {
        var current: Syntax? = node.parent
        while let candidate = current {
            if candidate.is(FunctionDeclSyntax.self)
                || candidate.is(InitializerDeclSyntax.self)
                || candidate.is(AccessorDeclSyntax.self)
                || namingIsShorthandGetterAccessorBlock(candidate)
                || candidate.is(ClosureExprSyntax.self)
                || candidate.is(DeinitializerDeclSyntax.self)
                || candidate.is(SubscriptDeclSyntax.self)
            {
                return true
            }
            if candidate.is(ExtensionDeclSyntax.self)
                || candidate.is(StructDeclSyntax.self)
                || candidate.is(ClassDeclSyntax.self)
                || candidate.is(EnumDeclSyntax.self)
                || candidate.is(ActorDeclSyntax.self)
                || candidate.is(ProtocolDeclSyntax.self)
            {
                return false
            }
            current = candidate.parent
        }
        return false
    }

    private func hasBooleanPrefix(_ name: Swift::String) -> Swift::Bool {
        namingCompoundBooleanPrefixes.contains { prefix in
            name.hasPrefix(prefix) && name.dropFirst(prefix.count).first?.isUppercase == true
        }
    }

    private func isBrand(_ name: Swift::String) -> Swift::Bool {
        guard let first = name.first else { return false }
        return namingCompoundTypeBrandTokenCitations[first.uppercased() + name.dropFirst()] != nil
    }

    private func isCompoundIdentifier(_ name: Swift::String) -> Bool {
        guard namingCompoundSwiftNativeIdiomCitations[name] == nil else {
            return false
        }
        if hasBooleanPrefix(name) || isBrand(name) {
            return false
        }
        var sawLowercase = false
        var sawUppercaseAfterLowercase = false
        for (offset, character) in name.enumerated() {
            if offset == 0 {
                guard character.isLowercase else {
                    return false
                }
                sawLowercase = true
                continue
            }
            if character.isUppercase, sawLowercase {
                sawUppercaseAfterLowercase = true
                break
            }
            if character.isLowercase || character.isNumber || character == "_" {
                continue
            }
            return false
        }
        return sawUppercaseAfterLowercase
    }

    private mutating func emit(_ reason: NamingCompoundReason, at position: AbsolutePosition) {
        let location = converter.location(for: position)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "compound identifier",
                message: reason.message
            )
        )
    }
}
