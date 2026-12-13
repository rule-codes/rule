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
                id: "existential parameter build tool plugin witness",
                source: "struct Stamp: BuildToolPlugin {}\n"
                    + "extension Stamp { func createBuildCommands(context: PluginContext, target: any Target) throws -> [Command] { [] } }",
                path: "Sources/Idiom Stamp/Stamp.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter target outside a build tool plugin",
                source: "struct Stamp {}\n"
                    + "extension Stamp { func createBuildCommands(context: PluginContext, target: any Target) throws -> [Command] { [] } }",
                path: "Sources/Idiom Consumer/Stamp.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "existential parameter markup visitor witness",
                source: "struct Converter: MarkupVisitor {}\n"
                    + "extension Converter { mutating func defaultVisit(_ markup: any Markup) -> Result { .init() } }",
                path: "Sources/Idiom Consumer/Converter.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter markup outside a markup visitor",
                source: "struct Converter {}\n"
                    + "extension Converter { mutating func defaultVisit(_ markup: any Markup) -> Result { .init() } }",
                path: "Sources/Idiom Consumer/Converter.swift",
                expectation: .findings(1)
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
                id: "existential parameter sendable key path",
                source: "init(_ keyPath: any WritableKeyPath<Root, Bool> & Sendable, read: any Swift.KeyPath<Root, Int> & Sendable) {}",
                path: "Sources/Idiom Consumer/Flag.swift",
                expectation: .clean
            ),
            .init(
                id: "existential parameter key path without sendable",
                source: "init(_ keyPath: any WritableKeyPath<Root, Bool>) {}",
                path: "Sources/Idiom Consumer/Flag.swift",
                expectation: .findings(1)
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
    + "`encode(to: any Encoder)` of a Codable type, "
    + "`createBuildCommands(context:target: any Target)` of a `BuildToolPlugin`, "
    + "`defaultVisit(_: any Markup)` of a `MarkupVisitor`, an Objective-C protocol of Apple's "
    + "frameworks (`any MTLTexture`), whose value is a class reference and is not boxed, and a "
    + "key path `any WritableKeyPath<Root, V> & Sendable`: key path types do not conform to `Sendable`, "
    + "so a generic or `some` refuses a key path literal, which is inferred `Sendable` only against the existential."

internal let idiomExistentialParameterNestedMessage: Swift::String =
    "[existential parameter] [SOURCE-EXISTENTIAL-PARAMETER]: `any P` inside a "
    + "parameter's type (for example `[any P]`) boxes each element. If the elements "
    + "share one concrete type, take `[some P]` or a generic `[T]`. If they must "
    + "differ, `some P` cannot express that: take a parameter pack "
    + "(`repeat each T` with `T: P`) or an enum of the concrete cases. "
    + "`any Error` is admitted."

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

internal func idiomExistentialParameterIsIsolated(_ type: TypeSyntax) -> Bool {
    guard let attributed = type.as(AttributedTypeSyntax.self) else { return false }
    return attributed.specifiers.contains { specifier in
        specifier.as(SimpleTypeSpecifierSyntax.self)?.specifier.tokenKind == .keyword(.isolated)
    }
}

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

internal let idiomExistentialParameterKeyPathKinds: Set<Swift::String> = [
    "AnyKeyPath", "PartialKeyPath", "KeyPath", "WritableKeyPath", "ReferenceWritableKeyPath",
]

internal let idiomExistentialParameterSendable: Set<Swift::String> = [
    "Sendable", "Swift.Sendable", "Swift::Sendable",
]

internal func idiomExistentialParameterIsSendableKeyPath(_ constraint: TypeSyntax) -> Bool {
    guard let composition = constraint.as(CompositionTypeSyntax.self), composition.elements.count == 2 else {
        return false
    }
    let types = composition.elements.map(\.type)
    return types.contains(where: idiomExistentialParameterKeyPathKind)
        && types.contains { idiomExistentialParameterSendable.contains($0.trimmedDescription) }
}

internal func idiomExistentialParameterKeyPathKind(_ type: TypeSyntax) -> Bool {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return idiomExistentialParameterKeyPathKinds.contains(identifier.name.text)
    }
    if let member = type.as(MemberTypeSyntax.self) {
        return member.baseType.trimmedDescription == "Swift"
            && idiomExistentialParameterKeyPathKinds.contains(member.name.text)
    }
    return false
}

extension Idiom {
    internal enum Witness {}
}

extension Idiom.Witness {
    static func matches(_ parameter: FunctionParameterSyntax, index: Lint.Source.Index) -> Bool {
        guard let list = parameter.parent?.as(FunctionParameterListSyntax.self),
            let signature = list.parent?.parent?.as(FunctionSignatureSyntax.self),
            let type = parameter.type.as(SomeOrAnyTypeSyntax.self),
            type.someOrAnySpecifier.tokenKind == .keyword(.any)
        else {
            return false
        }
        let label = parameter.firstName.text
        let constraint = type.constraint.trimmedDescription
        if let function = signature.parent, function.as(FunctionDeclSyntax.self)?.name.text == "createBuildCommands" {
            return list.count == 2 && label == "target"
                && ["Target", "PackagePlugin.Target", "PackagePlugin::Target"].contains(constraint)
                && Self.conforms(function, to: ["BuildToolPlugin", "PackagePlugin.BuildToolPlugin", "PackagePlugin::BuildToolPlugin"], index: index)
        }
        guard list.count == 1 else { return false }
        if let function = signature.parent, function.as(FunctionDeclSyntax.self)?.name.text == "defaultVisit" {
            return label == "_" && ["Markup", "Markdown.Markup", "Markdown::Markup"].contains(constraint)
                && Self.conforms(function, to: Self.markup, index: index)
        }
        return switch signature.parent {
        case let function? where function.as(FunctionDeclSyntax.self)?.name.text == "encode":
            label == "to" && ["Encoder", "Swift.Encoder", "Swift::Encoder"].contains(constraint)
                && Self.conforms(function, to: Self.coding("Encodable"), index: index)

        case let initializer? where initializer.is(InitializerDeclSyntax.self):
            label == "from" && ["Decoder", "Swift.Decoder", "Swift::Decoder"].contains(constraint)
                && Self.conforms(initializer, to: Self.coding("Decodable"), index: index)

        default:
            false
        }
    }

    static let markup: Set<Swift::String> = [
        "MarkupVisitor", "Markdown.MarkupVisitor", "Markdown::MarkupVisitor",
        "MarkupWalker", "Markdown.MarkupWalker", "Markdown::MarkupWalker",
        "MarkupRewriter", "Markdown.MarkupRewriter", "Markdown::MarkupRewriter",
    ]

    static func coding(_ requirement: Swift::String) -> Set<Swift::String> {
        [
            requirement, "Swift.\(requirement)", "Swift::\(requirement)",
            "Codable", "Swift.Codable", "Swift::Codable",
        ]
    }

    static func conforms(_ member: Syntax, to accepted: Set<Swift::String>, index: Lint.Source.Index) -> Bool {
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
