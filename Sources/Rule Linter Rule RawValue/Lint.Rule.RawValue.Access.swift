public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `raw value access` = Lint.Rule(
        id: "raw value access",
        default: .error,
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
                id: "raw value access local binding in an implementation",
                source: "extension Cardinal {\n"
                    + "    func sum() -> Int { let first = Self.zero; let next: Cardinal = make(); "
                    + "return first.rawValue + next.rawValue }\n"
                    + "}",
                path: "Sources/Raw Value Core/Sum.swift",
                expectation: .clean
            ),
            .init(
                id: "raw value access typealias parameter",
                source: "extension Cardinal {\n    typealias Count = Cardinal\n"
                    + "    func adding(_ other: Count) -> Int { other.rawValue }\n}",
                path: "Sources/Raw Value Core/Count.swift",
                expectation: .clean
            ),
            .init(
                id: "raw value access local binding of a foreign brand",
                source: "struct Holder {\n    var tag: Tag\n"
                    + "    func value(_ ordinal: Ordinal) -> Int { let tag = self.tag; let raw: Ordinal = ordinal; "
                    + "return tag.rawValue + raw.rawValue }\n}",
                path: "Sources/Raw Value Core/Holder.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "raw value access C enum constant",
                source: "#if canImport(Glibc)\nimport Glibc\n#endif\nfunc kind() -> Int32 { Int32(SOCK_STREAM.rawValue) }",
                path: "Sources/Raw Value Core/Socket.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if source.file.name.path.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            let visitor = RawValueAccessVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                importsCModule: rawValueImportsCModule(Syntax(source.tree)),
                index: source.index,
                aliases: rawValueTypeAliases(Syntax(source.tree))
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
    + "In a same-package implementation the rule reports only a receiver that is provably another type: a "
    + "local binding is judged by its written type or, without one, by what it is bound from, and a parameter "
    + "written as a typealias of the enclosing type is that type. "
    + "A C enum constant imported from a C system module (`SOCK_STREAM` "
    + "from Glibc, written in C's upper-case spelling) does NOT fire: its "
    + "raw value is the C integer itself, with no typed conversion above it. "
    + "An enum of the package with a raw type (`enum Role: String`) does NOT fire when the "
    + "receiver is a parameter of that type, or is named for it (`timing.restart` for `Restart`): its "
    + "raw value is the enum's spelling in the format it models, not a bypassed brand. "
    + "The code changes: call the typed operation, or move the conversion into the brand's own initializer."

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
        index.protocols(of: type).contains { conformance in
            let name = conformance.hasPrefix("Swift.") ? Swift::String(conformance.dropFirst(6)) : conformance
            return rawValueEnumRawTypes.contains(name)
        }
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
    let aliases: [Swift::String: Swift::String]
    var bodyDepth: Swift::Int = 0

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        importsCModule: Swift::Bool,
        index: Lint.Source.Index,
        aliases: [Swift::String: Swift::String] = [:]
    ) {
        self.importsCModule = importsCModule
        self.index = index
        self.aliases = aliases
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
        if let receiver = node.base, receiverIsUnprovenLocal(receiver, at: Syntax(node)) {
            return .visitChildren
        }
        let location = converter.location(
            for: node.declName.baseName.positionAfterSkippingLeadingTrivia
        )
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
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
        return namesEnclosingType(parameter.type, at: node)
    }

    /// Whether `type` is written as the enclosing type: `Self`, its name, or a typealias of either.
    private func namesEnclosingType(_ type: TypeSyntax, at node: Syntax) -> Swift::Bool {
        let enclosing = rawValueEnclosingTypeNames(at: node)
        var written = rawValueNormalizedTypeName(type)
        var seen: Swift::Set<Swift::String> = []
        while true {
            if written == "Self" || enclosing.contains(written) { return true }
            guard seen.insert(written).inserted, let target = aliases[written] else { return false }
            written = target
        }
    }

    /// A local binding in a same-package implementation that is not provably another type: one written as the
    /// enclosing type, or one without a written type bound from something that is not provably another type.
    private func receiverIsUnprovenLocal(_ receiver: ExprSyntax, at node: Syntax) -> Swift::Bool {
        guard !rawValueEnclosingTypeNames(at: node).isEmpty,
            let reference = rawValueStrippingUnwrap(receiver).as(DeclReferenceExprSyntax.self),
            rawValueEnclosingParameter(named: reference.baseName.text, at: node) == nil,
            let binding = rawValueLocalBinding(named: reference.baseName.text, at: node)
        else { return false }
        return !isProvablyForeign(binding, at: node, depth: 0)
    }

    private func isProvablyForeign(
        _ binding: (type: TypeSyntax?, initializer: ExprSyntax?),
        at node: Syntax,
        depth: Swift::Int
    ) -> Swift::Bool {
        if let type = binding.type { return !namesEnclosingType(type, at: node) }
        guard let initializer = binding.initializer, depth < 8 else { return false }
        return isProvablyForeign(initializer, at: node, depth: depth + 1)
    }

    /// Whether the value `expression` gives is provably of another type than the enclosing one: a stored member,
    /// an element of a collection, a parameter written as another type, or a binding of one of those. A call, a
    /// literal or a static member of the enclosing type proves nothing.
    private func isProvablyForeign(_ expression: ExprSyntax, at node: Syntax, depth: Swift::Int) -> Swift::Bool {
        let expression = rawValueStrippingUnwrap(expression)
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            let name = reference.baseName.text
            if name == "self" { return false }
            if let parameter = rawValueEnclosingParameter(named: name, at: node) {
                return !namesEnclosingType(parameter.type, at: node)
            }
            if let binding = rawValueLocalBinding(named: name, at: Syntax(reference)) {
                return isProvablyForeign(binding, at: node, depth: depth)
            }
            return !(name.first?.isUppercase ?? false)
        }
        if let member = expression.as(MemberAccessExprSyntax.self) {
            guard let base = member.base else { return false }
            if let type = base.as(DeclReferenceExprSyntax.self)?.baseName.text,
                type == "Self" || rawValueEnclosingTypeNames(at: node).contains(type)
            {
                return false
            }
            return !isTypeChain(base)
        }
        return expression.is(SubscriptCallExprSyntax.self)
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

/// The typealiases a file declares, from each alias to the name of the type it stands for.
internal func rawValueTypeAliases(_ tree: Syntax) -> [Swift::String: Swift::String] {
    var aliases: [Swift::String: Swift::String] = [:]
    for node in tree.tokens(viewMode: .sourceAccurate) {
        guard node.tokenKind == .keyword(.typealias),
            let declaration = node.parent?.as(TypeAliasDeclSyntax.self)
        else { continue }
        aliases[declaration.name.text] = rawValueNormalizedTypeName(declaration.initializer.value)
    }
    return aliases
}

internal func rawValueStrippingUnwrap(_ expression: ExprSyntax) -> ExprSyntax {
    var current = expression
    while true {
        if let optional = current.as(OptionalChainingExprSyntax.self) {
            current = optional.expression
            continue
        }
        if let forced = current.as(ForceUnwrapExprSyntax.self) {
            current = forced.expression
            continue
        }
        return current
    }
}

/// The written type and the initial value of the nearest local `let` or `var` named `name` before `node` in the
/// enclosing function-like body: a declaration in an earlier statement, a `guard let`, or an `if let` or `while
/// let` whose body holds `node`.
internal func rawValueLocalBinding(
    named name: Swift::String,
    at node: Syntax
) -> (type: TypeSyntax?, initializer: ExprSyntax?)? {
    func bound(_ conditions: ConditionElementListSyntax) -> (type: TypeSyntax?, initializer: ExprSyntax?)? {
        for condition in conditions.reversed() {
            guard let binding = condition.condition.as(OptionalBindingConditionSyntax.self),
                binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == name
            else { continue }
            return (binding.typeAnnotation?.type, binding.initializer?.value)
        }
        return nil
    }
    var child: Syntax = node
    var current: Syntax? = node.parent
    while let candidate = current {
        if candidate.is(FunctionDeclSyntax.self) || candidate.is(InitializerDeclSyntax.self)
            || candidate.is(AccessorDeclSyntax.self) || candidate.is(DeinitializerDeclSyntax.self)
            || candidate.is(SubscriptDeclSyntax.self) || rawValueIsShorthandGetterAccessorBlock(candidate)
            || candidate.is(MemberBlockSyntax.self)
        {
            return nil
        }
        if let items = candidate.as(CodeBlockItemListSyntax.self) {
            for item in items.reversed() where item.position < child.position {
                if let variable = item.item.as(VariableDeclSyntax.self) {
                    for binding in variable.bindings
                    where binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == name {
                        return (binding.typeAnnotation?.type, binding.initializer?.value)
                    }
                }
                if let guardStatement = item.item.as(GuardStmtSyntax.self), let found = bound(guardStatement.conditions) {
                    return found
                }
            }
        }
        if let ifExpression = candidate.as(IfExprSyntax.self), child.id == Syntax(ifExpression.body).id,
            let found = bound(ifExpression.conditions)
        {
            return found
        }
        if let whileStatement = candidate.as(WhileStmtSyntax.self), child.id == Syntax(whileStatement.body).id,
            let found = bound(whileStatement.conditions)
        {
            return found
        }
        child = candidate
        current = candidate.parent
    }
    return nil
}

private func rawValueIsShorthandGetterAccessorBlock(_ node: Syntax) -> Swift::Bool {
    guard let block = node.as(AccessorBlockSyntax.self) else { return false }
    if case .getter = block.accessors { return true }
    return false
}
