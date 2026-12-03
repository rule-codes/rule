public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `raw value access` = Lint.Rule(
        id: "raw value access",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "raw value access consumer",
                source: "func value(_ tag: Tag) -> Int { tag.rawValue }",
                path: "Sources/Raw Value Core/Consumer.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw value access consumer in tests",
                source: "func value(_ tag: Tag) -> Int { tag.rawValue }",
                path: "Tests/Raw Value Tests/Consumer.swift",
                expectation: .clean
            ),
            .init(
                id: "raw value access initializer boundary",
                source: "struct Wrapper { init(_ tag: Tag) { _ = tag.rawValue } }",
                path: "Sources/Raw Value Core/Wrapper.swift",
                expectation: .clean
            ),
            .init(
                id: "raw value access enclosing self",
                source: "struct Tag { func value() -> Int { self.rawValue } }",
                path: "Sources/Raw Value Core/Tag.swift",
                expectation: .clean
            ),
            .init(
                id: "raw value access raw-valued enum of the package",
                source: "public enum Restart: String { case always }\n"
                    + "func attribute(_ timing: Timing) -> String? { timing.restart?.rawValue }\n"
                    + "func role(_ role: Accessibility.Role) -> String { role.rawValue }\n"
                    + "public enum Role: String { case img }",
                path: "Sources/Raw Value Core/Attribute.swift",
                expectation: .clean
            ),
            .init(
                id: "raw value access brand of the package",
                source: "public struct Restart: RawRepresentable { public var rawValue: Int }\n"
                    + "func attribute(_ timing: Timing) -> Int? { timing.restart?.rawValue }",
                path: "Sources/Raw Value Core/Attribute.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw value access C enum constant",
                source: "#if canImport(Glibc)\nimport Glibc\n#endif\nfunc kind() -> Int32 { Int32(SOCK_STREAM.rawValue) }",
                path: "Sources/Raw Value Core/Socket.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if source.file.filePath.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            let visitor = RawValueAccessVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                importsCModule: rawValueImportsCModule(Syntax(source.tree)),
                index: source.index
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

@usableFromInline
internal let rawValueAccessMessage: Swift::String =
    "[raw value access] [PATTERN-017]: `.rawValue` at a "
    + "consumer call site bypasses the typed-conversion ladder. These "
    + "accessors are reserved for the brand-newtype's own initializers — "
    + "the typed-conversion boundary the ladder terminates in — and "
    + "same-package implementations. Only the directly enclosing "
    + "initializer counts; a closure or nested function inside an "
    + "initializer is ordinary consumer code and still fires. Prefer the "
    + "typed operation. Same-package implementation sites do NOT fire when "
    + "the receiver is the enclosing type's own instance — `self.rawValue`, "
    + "or a parameter written `Self` / the enclosing type's own name (the "
    + "brand's own operators and serializers). A stored member of `self` "
    + "(`self.tag.rawValue`) is a foreign brand and still fires. "
    + "**Accept-as-warning** disposition (rule fires legitimately, leave "
    + "the warning): a same-package implementation whose receiver is "
    + "neither of those two spellings — a local `let` bound from a foreign "
    + "brand, or a parameter written as a typealias of the enclosing type. "
    + "Whether two written names denote one type is type-checker knowledge, "
    + "not syntax; the warning is the review signal. "
    + "A C enum constant imported from a C system module (`SOCK_STREAM` "
    + "from Glibc, written in C's upper-case spelling) does NOT fire: its "
    + "raw value is the C integer itself, with no typed conversion above it. "
    + "An enum of the package with a raw type (`enum Role: String`) does NOT fire when the "
    + "receiver is a parameter of that type, or is named for it (`timing.restart` for `Restart`): its "
    + "raw value is the enum's spelling in the format it models, not a bypassed brand. "
    + "Suppress with "
    + "`// swift-linter:disable:next raw value access` and a `// REASON:` "
    + "continuation for legitimate same-package use."

internal let rawValueCSystemModules: Swift::Set<Swift::String> = [
    "Glibc", "Musl", "Darwin", "WinSDK", "ucrt", "Android", "Bionic", "WASILibc",
]

internal func rawValueImportsCModule(_ tree: Syntax) -> Swift::Bool {
    tree.tokens(viewMode: .sourceAccurate).contains { token in
        guard case .identifier(let name) = token.tokenKind,
            rawValueCSystemModules.contains(name),
            let path = token.parent?.as(ImportPathComponentSyntax.self)
        else { return false }
        return path.parent?.parent?.is(ImportDeclSyntax.self) ?? false
    }
}

internal func rawValueIsCConstantName(_ name: Swift::String) -> Swift::Bool {
    name.contains("_")
        && name.first.map { $0.isUppercase || $0 == "_" } == true
        && name.allSatisfy { $0 == "_" || $0.isNumber || ($0.isLetter && $0.isUppercase) }
}

internal let rawValueAccessFlaggedAccessors: Swift::Set<Swift::String> = ["rawValue"]

internal func rawValueEnclosingParameter(
    named name: Swift::String,
    at node: Syntax
) -> FunctionParameterSyntax? {
    var current: Syntax? = node.parent
    while let candidate = current {
        if candidate.is(ClosureExprSyntax.self) { return nil }
        var parameters: FunctionParameterListSyntax?
        if let function = candidate.as(FunctionDeclSyntax.self) {
            parameters = function.signature.parameterClause.parameters
        } else if let initializer = candidate.as(InitializerDeclSyntax.self) {
            parameters = initializer.signature.parameterClause.parameters
        } else if let subscriptDecl = candidate.as(SubscriptDeclSyntax.self) {
            parameters = subscriptDecl.parameterClause.parameters
        }
        if let parameters {
            for parameter in parameters
            where (parameter.secondName ?? parameter.firstName).text == name {
                return parameter
            }
            return nil
        }
        current = candidate.parent
    }
    return nil
}

internal func rawValueNormalizedTypeName(_ type: TypeSyntax) -> Swift::String {
    var current = type
    while true {
        if let attributed = current.as(AttributedTypeSyntax.self) {
            current = attributed.baseType
            continue
        }
        if let optional = current.as(OptionalTypeSyntax.self) {
            current = optional.wrappedType
            continue
        }
        if let implicit = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            current = implicit.wrappedType
            continue
        }
        break
    }
    if let member = current.as(MemberTypeSyntax.self) { return member.name.text }
    if let identifier = current.as(IdentifierTypeSyntax.self) { return identifier.name.text }
    return current.trimmedDescription
}

internal func rawValueEnclosingTypeNames(at node: Syntax) -> Swift::Set<Swift::String> {
    var names: Swift::Set<Swift::String> = []
    var current: Syntax? = node.parent
    while let candidate = current {
        if let structDecl = candidate.as(StructDeclSyntax.self) {
            names.insert(structDecl.name.text)
        }
        if let classDecl = candidate.as(ClassDeclSyntax.self) { names.insert(classDecl.name.text) }
        if let enumDecl = candidate.as(EnumDeclSyntax.self) { names.insert(enumDecl.name.text) }
        if let actorDecl = candidate.as(ActorDeclSyntax.self) { names.insert(actorDecl.name.text) }
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            names.insert(rawValueNormalizedTypeName(extensionDecl.extendedType))
        }
        current = candidate.parent
    }
    return names
}

/// The raw types an enum can declare: its raw value is its spelling, not a brand's storage.
internal let rawValueEnumRawTypes: Swift::Set<Swift::String> = [
    "String", "Character", "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32",
    "UInt64", "Double", "Float",
]

/// Whether `receiver` holds an enum of the package with a raw type: a parameter written as that enum, or a
/// value named for it (`restart`, `timing.restart?` for `Restart`).
internal func rawValueReceiverIsRawValuedEnum(
    _ receiver: ExprSyntax,
    at node: Syntax,
    index: Lint.Source.Index
) -> Swift::Bool {
    func isRawValued(_ type: Swift::String) -> Swift::Bool {
        !index.protocols(of: type).isDisjoint(with: rawValueEnumRawTypes)
    }
    var current = receiver
    while true {
        if let optional = current.as(OptionalChainingExprSyntax.self) {
            current = optional.expression
            continue
        }
        if let forced = current.as(ForceUnwrapExprSyntax.self) {
            current = forced.expression
            continue
        }
        break
    }
    let name: Swift::String
    if let reference = current.as(DeclReferenceExprSyntax.self) {
        name = reference.baseName.text
        if let parameter = rawValueEnclosingParameter(named: name, at: node) {
            return isRawValued(rawValueNormalizedTypeName(parameter.type))
        }
    } else if let member = current.as(MemberAccessExprSyntax.self), member.base != nil {
        name = member.declName.baseName.text
    } else {
        return false
    }
    guard let first = name.first, first.isLowercase else { return false }
    return isRawValued(first.uppercased() + name.dropFirst())
}

internal final class RawValueAccessVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []
    let importsCModule: Swift::Bool
    let index: Lint.Source.Index
    var bodyDepth: Swift::Int = 0

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        importsCModule: Swift::Bool,
        index: Lint.Source.Index
    ) {
        self.importsCModule = importsCModule
        self.index = index
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        bodyDepth += 1
        return .visitChildren
    }
    override func visitPost(_: FunctionDeclSyntax) {
        bodyDepth -= 1
    }
    override func visit(_: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        bodyDepth += 1
        return .visitChildren
    }
    override func visitPost(_: InitializerDeclSyntax) {
        bodyDepth -= 1
    }
    override func visit(_: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        bodyDepth += 1
        return .visitChildren
    }
    override func visitPost(_: DeinitializerDeclSyntax) {
        bodyDepth -= 1
    }
    override func visit(_: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
        bodyDepth += 1
        return .visitChildren
    }
    override func visitPost(_: ClosureExprSyntax) {
        bodyDepth -= 1
    }
    override func visit(_: AccessorDeclSyntax) -> SyntaxVisitorContinueKind {
        bodyDepth += 1
        return .visitChildren
    }
    override func visitPost(_: AccessorDeclSyntax) {
        bodyDepth -= 1
    }
    override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind {
        if rawValueIsShorthandGetterAccessorBlock(Syntax(node)) {
            bodyDepth += 1
        }
        return .visitChildren
    }
    override func visitPost(_ node: AccessorBlockSyntax) {
        if rawValueIsShorthandGetterAccessorBlock(Syntax(node)) {
            bodyDepth -= 1
        }
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard bodyDepth > 0 else { return .visitChildren }
        let name = node.declName.baseName.text
        guard rawValueAccessFlaggedAccessors.contains(name) else {
            return .visitChildren
        }
        if isDirectlyInsideInitializer(Syntax(node)) {
            return .visitChildren
        }
        if let receiver = node.base, receiverLooksLikeEnumCaseAccess(receiver) {
            return .visitChildren
        }
        if importsCModule, let receiver = node.base?.as(DeclReferenceExprSyntax.self),
            rawValueIsCConstantName(receiver.baseName.text)
        {
            return .visitChildren
        }
        if let receiver = node.base, receiverIsEnclosingTypeInstance(receiver, at: Syntax(node)) {
            return .visitChildren
        }
        if let receiver = node.base, rawValueReceiverIsRawValuedEnum(receiver, at: Syntax(node), index: index) {
            return .visitChildren
        }
        let location = converter.location(
            for: node.declName.baseName.positionAfterSkippingLeadingTrivia
        )
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.fileID,
                    filePath: source.filePath,
                    line: location.line,
                    column: location.column
                ),
                severity: severity,
                identifier: "raw value access",
                message: rawValueAccessMessage
            )
        )
        return .visitChildren
    }

    private func isDirectlyInsideInitializer(_ node: Syntax) -> Swift::Bool {
        var current: Syntax? = node.parent
        while let candidate = current {
            if candidate.is(InitializerDeclSyntax.self) { return true }
            if candidate.is(FunctionDeclSyntax.self)
                || candidate.is(AccessorDeclSyntax.self)
                || rawValueIsShorthandGetterAccessorBlock(candidate)
                || candidate.is(ClosureExprSyntax.self)
                || candidate.is(DeinitializerDeclSyntax.self)
                || candidate.is(SubscriptDeclSyntax.self)
            {
                return false
            }
            current = candidate.parent
        }
        return false
    }

    private func receiverIsEnclosingTypeInstance(
        _ receiver: ExprSyntax,
        at node: Syntax
    ) -> Swift::Bool {
        guard let reference = receiver.as(DeclReferenceExprSyntax.self) else { return false }
        let name = reference.baseName.text
        if name == "self" { return true }
        guard let parameter = rawValueEnclosingParameter(named: name, at: node) else {
            return false
        }
        let written = rawValueNormalizedTypeName(parameter.type)
        if written == "Self" { return true }
        return rawValueEnclosingTypeNames(at: node).contains(written)
    }

    private func receiverLooksLikeEnumCaseAccess(_ base: ExprSyntax) -> Swift::Bool {
        guard let caseAccess = base.as(MemberAccessExprSyntax.self),
            let typeBase = caseAccess.base
        else { return false }
        return isTypeChain(typeBase)
    }

    private func isTypeChain(_ expr: ExprSyntax) -> Swift::Bool {
        if let ref = expr.as(DeclReferenceExprSyntax.self) {
            return ref.baseName.text.first?.isUppercase ?? false
        }
        if let member = expr.as(MemberAccessExprSyntax.self),
            let base = member.base
        {
            return isTypeChain(base)
                && (member.declName.baseName.text.first?.isUppercase ?? false)
        }
        return false
    }
}

private func rawValueIsShorthandGetterAccessorBlock(_ node: Syntax) -> Swift::Bool {
    guard let block = node.as(AccessorBlockSyntax.self) else { return false }
    if case .getter = block.accessors { return true }
    return false
}
