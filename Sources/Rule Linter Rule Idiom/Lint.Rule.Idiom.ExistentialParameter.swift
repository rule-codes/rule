public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `existential parameter` = Lint.Rule(
        id: "existential parameter",
        default: .warning,
        controls: [
            .init(
                id: "existential parameter any protocol",
                source: "func render(_ view: any View) {}",
                path: "Sources/Idiom Consumer/Render.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "existential parameter generic",
                source: "func render(_ view: some View) {}",
                path: "Sources/Idiom Consumer/Render.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter any error",
                source: "func report(_ error: any Error) {}",
                path: "Sources/Idiom Consumer/Report.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter encodable witness",
                source: "extension Box: Encodable { func encode(to encoder: any Encoder) throws {} }",
                path: "Sources/Idiom Consumer/Box.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter decodable witness",
                source: "extension Box: Decodable { init(from decoder: any Decoder) throws {} }",
                path: "Sources/Idiom Consumer/Box.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter encoder outside witness",
                source: "func log(_ encoder: any Encoder) {}",
                path: "Sources/Idiom Consumer/Log.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "existential parameter decodable witness of a conformance in another file",
                source: "extension Box { public init(from decoder: any Decoder) throws {} }",
                path: "Sources/Idiom Consumer/Box+Decodable.swift",
                expectation: .clean,
                files: ["Sources/Idiom Consumer/Box.swift": "public struct Box: Decodable {}"]
            ),
            .init(
                id: "existential parameter isolation",
                source: "func run(isolation: isolated (any Actor)? = #isolation) async {}\n"
                    + "func next(on actor: isolated any Actor) async {}",
                path: "Sources/Idiom Consumer/Run.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter objective-c protocol",
                source: "func encode(into buffer: any MTLCommandBuffer, layer: any CAMetalDrawable) {}",
                path: "Sources/Idiom Consumer/Encode.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter test",
                source: "func render(_ view: any View) {}",
                path: "Tests/Idiom Consumer Tests/Render.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            let visitor = IdiomExistentialParameterVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                index: source.index
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

@usableFromInline
internal let idiomExistentialParameterMessage: Swift::String =
    "[existential parameter] [SOURCE-EXISTENTIAL-PARAMETER]: a parameter typed "
    + "`any P` boxes its argument and erases its type; take `some P` or a "
    + "generic parameter instead. `any Error` is admitted, and so are signatures the "
    + "language or a protocol fixes: an `isolated` actor parameter, `init(from: any Decoder)` and "
    + "`encode(to: any Encoder)` of a Codable type, and an Objective-C protocol of Apple's "
    + "frameworks (`any MTLTexture`), whose value is a class reference and is not boxed."

internal let idiomExistentialParameterNestedMessage: Swift::String =
    "[existential parameter] [SOURCE-EXISTENTIAL-PARAMETER]: `any P` inside a "
    + "parameter's type (for example `[any P]`) boxes each element. If the elements "
    + "share one concrete type, take `[some P]` or a generic `[T]`. If they must "
    + "differ, `some P` cannot express that: take a parameter pack "
    + "(`repeat each T` with `T: P`) or an enum of the concrete cases. "
    + "`any Error` is admitted."

internal final class IdiomExistentialParameterVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let index: Lint.Source.Index
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        index: Lint.Source.Index
    ) {
        self.index = index
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        guard !IdiomExistentialParameterCodableWitness.matches(node, index: index) else {
            return .visitChildren
        }
        if idiomExistentialParameterIsIsolated(node.type) {
            return .visitChildren
        }
        let finder = IdiomExistentialParameterFinder(viewMode: .sourceAccurate)
        finder.walk(node.type)
        let topLevel = idiomExistentialParameterUnwrapped(node.type).is(SomeOrAnyTypeSyntax.self)
        for position in finder.positions {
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
                    identifier: "existential parameter",
                    message: topLevel ? idiomExistentialParameterMessage : idiomExistentialParameterNestedMessage
                )
            )
        }
        return .visitChildren
    }
}

internal func idiomExistentialParameterUnwrapped(_ type: TypeSyntax) -> TypeSyntax {
    if let attributed = type.as(AttributedTypeSyntax.self) {
        return idiomExistentialParameterUnwrapped(attributed.baseType)
    }
    if let optional = type.as(OptionalTypeSyntax.self) {
        return idiomExistentialParameterUnwrapped(optional.wrappedType)
    }
    if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
        return idiomExistentialParameterUnwrapped(only.type)
    }
    return type
}

/// An `isolated` parameter names the actor a call runs on; the language takes `any Actor` there.
internal func idiomExistentialParameterIsIsolated(_ type: TypeSyntax) -> Bool {
    guard let attributed = type.as(AttributedTypeSyntax.self) else { return false }
    return attributed.specifiers.contains { specifier in
        specifier.as(SimpleTypeSpecifierSyntax.self)?.specifier.tokenKind == .keyword(.isolated)
    }
}

/// The prefixes of Apple's Objective-C framework protocols (`MTLTexture`, `CAMetalDrawable`): an existential
/// of one is a class reference, not a box.
internal let idiomExistentialParameterObjectiveCPrefixes: [Swift::String] = [
    "MTL", "MTK", "CA", "NS", "UI", "CK", "AV", "WK",
]

internal func idiomExistentialParameterIsObjectiveCProtocol(_ constraint: Swift::String) -> Bool {
    idiomExistentialParameterObjectiveCPrefixes.contains { prefix in
        guard constraint.hasPrefix(prefix) else { return false }
        let rest = constraint.dropFirst(prefix.count)
        return rest.first?.isUppercase == true && rest.dropFirst().first?.isLowercase == true
    }
}

internal enum IdiomExistentialParameterCodableWitness {
    static func matches(_ parameter: FunctionParameterSyntax, index: Lint.Source.Index) -> Bool {
        guard let list = parameter.parent?.as(FunctionParameterListSyntax.self), list.count == 1,
            let signature = list.parent?.parent?.as(FunctionSignatureSyntax.self),
            let type = parameter.type.as(SomeOrAnyTypeSyntax.self),
            type.someOrAnySpecifier.tokenKind == .keyword(.any)
        else {
            return false
        }
        let label = parameter.firstName.text
        let constraint = type.constraint.trimmedDescription
        return switch signature.parent {
        case let function? where function.as(FunctionDeclSyntax.self)?.name.text == "encode":
            label == "to" && ["Encoder", "Swift.Encoder", "Swift::Encoder"].contains(constraint)
                && Self.conforms(function, to: "Encodable", index: index)

        case let initializer? where initializer.is(InitializerDeclSyntax.self):
            label == "from" && ["Decoder", "Swift.Decoder", "Swift::Decoder"].contains(constraint)
                && Self.conforms(initializer, to: "Decodable", index: index)

        default:
            false
        }
    }

    static func conforms(_ member: Syntax, to requirement: Swift::String, index: Lint.Source.Index) -> Bool {
        let accepted: Set<Swift::String> = [
            requirement, "Swift.\(requirement)", "Swift::\(requirement)",
            "Codable", "Swift.Codable", "Swift::Codable",
        ]
        guard
            let group = sequence(first: member, next: \.parent)
                .dropFirst()
                .lazy
                .compactMap({ $0.asProtocol((any DeclGroupSyntax).self) })
                .first
        else {
            return false
        }
        if group.inheritanceClause?.inheritedTypes.contains(where: { accepted.contains($0.type.trimmedDescription) })
            ?? false
        {
            return true
        }
        let owner: Swift::String? =
            if let decl = group.as(ExtensionDeclSyntax.self) {
                decl.extendedType.trimmedDescription
            } else if let decl = group.asProtocol((any NamedDeclSyntax).self) {
                decl.name.text
            } else {
                nil
            }
        guard let owner else { return false }
        return !index.protocols(reachableFrom: owner).isDisjoint(with: accepted)
    }
}

internal final class IdiomExistentialParameterFinder: SyntaxVisitor {
    var positions: [AbsolutePosition] = []

    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        let constraint = node.constraint.trimmedDescription
        if node.someOrAnySpecifier.tokenKind == .keyword(.any),
            constraint != "Error", constraint != "Swift.Error", constraint != "Swift::Error",
            !idiomExistentialParameterIsObjectiveCProtocol(constraint)
        {
            positions.append(node.positionAfterSkippingLeadingTrivia)
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionTypeSyntax) -> SyntaxVisitorContinueKind {
        .skipChildren
    }
}
