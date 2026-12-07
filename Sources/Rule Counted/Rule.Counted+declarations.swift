public import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Counted {
    /// The public declarations of one source file that a counted call could be written for, refused ones included.
    ///
    /// Members of a public type, of an extension, and top-level functions are read. A member is public when it is
    /// marked `public` or `open`, or when it is unmarked in a `public extension`. Deprecated, unavailable, `@_spi` and
    /// underscored declarations, protocol requirements and stored instance properties are left out. Generic
    /// parameters and their requirements are kept, so the plan can give each a concrete type.
    public static func declarations(in text: Swift.String) -> [Declaration] {
        let reader = Reader(viewMode: .sourceAccurate)
        reader.walk(Parser.parse(source: text))
        return reader.found
    }

    /// The types one source file declares, by their full name without module qualifiers, with their generic
    /// parameters.
    public static func shapes(in text: Swift.String) -> [Swift.String: Shape] {
        types(in: text).shapes
    }

    /// The generic types, protocols and conformances one source file declares.
    public static func types(in text: Swift.String) -> Types {
        let reader = Reader(viewMode: .sourceAccurate)
        reader.walk(Parser.parse(source: text))
        return .init(shapes: reader.shapes, protocols: reader.protocols, conformances: reader.conformances, aliases: reader.aliases)
    }

    /// The modules a source file imports where its users see them: `public`, `@_exported` or unmarked imports.
    /// The counted suite imports them too, so a call on `Foundation.Data` names a module it can see.
    public static func imports(in text: Swift.String) -> [Swift.String] {
        Parser.parse(source: text).statements.compactMap { statement in
            guard let decl = statement.item.as(ImportDeclSyntax.self), decl.importKindSpecifier == nil else { return nil }
            let hidden = decl.modifiers.contains { ["internal", "private", "fileprivate", "package"].contains($0.name.text) }
            guard !hidden, decl.path.count == 1, let name = decl.path.first?.name.text else { return nil }
            return name
        }
    }

    /// The calls hand-written counted calls name: the first argument of each `record("...", ...)` in `text`.
    public static func recorded(in text: Swift.String) -> Swift.Set<Swift.String> {
        var names: Swift.Set<Swift.String> = []
        var rest = Swift.Substring(text)
        while let start = rest.firstRange(of: "record(\"") {
            rest = rest[start.upperBound...]
            guard let end = rest.firstIndex(of: "\"") else { break }
            names.insert(Swift.String(rest[..<end]))
            rest = rest[end...]
        }
        return names
    }

    /// A type or protocol name without `Swift.`, module selectors and backticks.
    static func plain(_ type: Swift.String) -> Swift.String {
        unqualified(type).replacing("`", with: "")
    }
}

private final class Reader: SyntaxVisitor {
    /// An enclosing type or extension: its name as written, whether its members can be public, what it requires of
    /// generic parameters, and whether it is a class.
    struct Scope {
        let name: Swift.String
        let open: Swift.Bool
        let defaultPublic: Swift.Bool
        let requirements: [Rule.Counted.Requirement]
        let isClass: Swift.Bool
        var isActor = false
        var isNoncopyable = false
    }

    var scopes: [Scope] = []
    var found: [Rule.Counted.Declaration] = []
    var shapes: [Swift.String: Rule.Counted.Shape] = [:]
    var protocols: [Swift.String: [Swift.String]] = [:]
    var conformances: [Rule.Counted.Conformance] = []
    var aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)] = [:]
    var functionDepth = 0

    var owner: Swift.String? {
        guard !scopes.isEmpty else { return nil }
        return scopes.map(\.name).joined(separator: ".")
    }

    var requirements: [Rule.Counted.Requirement] { scopes.flatMap(\.requirements) }

    func push(
        name: Swift.String,
        modifiers: DeclModifierListSyntax,
        attributes: AttributeListSyntax,
        generics: GenericParameterClauseSyntax?,
        where clause: GenericWhereClauseSyntax?,
        inherits: InheritanceClauseSyntax? = nil,
        isClass: Swift.Bool = false,
        isActor: Swift.Bool = false
    ) {
        let visible = Self.isPublic(modifiers) && !Self.hidden(attributes) && !name.hasPrefix("_")
        let enclosing = scopes.last?.open ?? true
        let (parameters, own) = Self.generics(generics)
        let requirements = own + Self.requirements(clause)
        let inherited = inherits.map { $0.inheritedTypes.map { $0.type.trimmedDescription } } ?? []
        var scope = Scope(name: name, open: visible && enclosing, defaultPublic: false, requirements: requirements, isClass: isClass || isActor)
        scope.isActor = isActor
        scope.isNoncopyable = inherited.contains { $0.replacing(" ", with: "").contains("~Copyable") }
        let outer = owner
        scopes.append(scope)
        if let owner {
            shapes[Rule.Counted.unqualified(owner)] = .init(parameters: parameters, requirements: requirements)
            let protocols = inherited.flatMap(Self.protocols)
            if !protocols.isEmpty { conformances.append(.init(type: Rule.Counted.unqualified(owner), protocols: protocols, scope: outer)) }
        }
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(
            name: node.name.text,
            modifiers: node.modifiers,
            attributes: node.attributes,
            generics: node.genericParameterClause,
            where: node.genericWhereClause,
            inherits: node.inheritanceClause
        )
        return .visitChildren
    }
    override func visitPost(_ node: StructDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(
            name: node.name.text,
            modifiers: node.modifiers,
            attributes: node.attributes,
            generics: node.genericParameterClause,
            where: node.genericWhereClause,
            inherits: node.inheritanceClause
        )
        return .visitChildren
    }
    override func visitPost(_ node: EnumDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(
            name: node.name.text,
            modifiers: node.modifiers,
            attributes: node.attributes,
            generics: node.genericParameterClause,
            where: node.genericWhereClause,
            inherits: node.inheritanceClause,
            isClass: true
        )
        return .visitChildren
    }
    override func visitPost(_ node: ClassDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(
            name: node.name.text,
            modifiers: node.modifiers,
            attributes: node.attributes,
            generics: node.genericParameterClause,
            where: node.genericWhereClause,
            inherits: node.inheritanceClause,
            isActor: true
        )
        return .visitChildren
    }
    override func visitPost(_ node: ActorDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    /// The count builds for macOS and Linux, never for Embedded Swift: a clause taken only under
    /// `hasFeature(Embedded)`, or the clauses after `#if !hasFeature(Embedded)`, are not read. A declaration read
    /// under a clause keeps the part of the clause's condition that names only the platform, so the compiler can
    /// say whether the declaration exists where the count runs.
    override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
        var embeddedOnly = false
        var earlier: [Swift.String] = []
        for clause in node.clauses {
            let written = clause.condition.map { $0.trimmedDescription.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            let condition = written.map { $0.filter { !$0.isWhitespace } }
            let platform = written.flatMap { Rule.Counted.Declaration.isPlatform($0) ? $0 : nil }
            defer { if let platform { earlier.append("!(\(platform))") } }
            if condition == "hasFeature(Embedded)" {
                continue
            }
            if !embeddedOnly {
                let start = found.count
                walk(clause)
                let terms = earlier + (platform.map { ["(\($0))"] } ?? [])
                if !terms.isEmpty {
                    for index in start..<found.count {
                        found[index].condition = (terms + (found[index].condition.map { [$0] } ?? [])).joined(separator: " && ")
                    }
                }
            }
            if condition == "!hasFeature(Embedded)" { embeddedOnly = true }
        }
        return .skipChildren
    }

    /// A protocol's name and what it inherits are kept, so a conformer of it can be found; its requirements are
    /// not calls of their own.
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        let name = (owner.map { "\($0)." } ?? "") + node.name.text
        let inherited = node.inheritanceClause.map { $0.inheritedTypes.flatMap { Self.protocols($0.type.trimmedDescription) } } ?? []
        protocols[Rule.Counted.plain(name)] = inherited
        return .skipChildren
    }

    /// A type alias is kept, so a protocol named through one (`Checkpoint.Protocol`) is found.
    override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        let name = (owner.map { "\($0)." } ?? "") + node.name.text
        aliases[Rule.Counted.plain(name)] = (node.initializer.value.trimmedDescription, owner)
        return .skipChildren
    }

    /// A macro is not a declaration of the count: it is expanded when its caller is compiled, and no call of it runs.
    override func visit(_ node: MacroDeclSyntax) -> SyntaxVisitorContinueKind {
        .skipChildren
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0, scopes.isEmpty else { return .skipChildren }
        if let clause = node.inheritanceClause {
            let protocols = clause.inheritedTypes.flatMap { Self.protocols($0.type.trimmedDescription) }
            let type = Rule.Counted.unqualified(node.extendedType.trimmedDescription)
            conformances.append(.init(type: type, protocols: protocols, requirements: Self.requirements(node.genericWhereClause), scope: type))
        }
        scopes.append(
            .init(
                name: node.extendedType.trimmedDescription,
                open: !Self.hidden(node.attributes) && !Self.isPrivate(node.modifiers),
                defaultPublic: Self.isPublic(node.modifiers),
                requirements: Self.requirements(node.genericWhereClause),
                isClass: false
            )
        )
        return .visitChildren
    }
    override func visitPost(_ node: ExtensionDeclSyntax) { if functionDepth == 0, scopes.count == 1 { scopes.removeLast() } }

    /// Whether a member with these modifiers is public where it is declared.
    func memberIsPublic(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
        guard let scope = scopes.last else { return Self.isPublic(modifiers) }
        guard scope.open else { return false }
        if Self.isPublic(modifiers) { return true }
        return scope.defaultPublic && !Self.hasAccess(modifiers)
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        defer { functionDepth += 1 }
        guard functionDepth == 0, memberIsPublic(node.modifiers), !Self.hidden(node.attributes) else { return .skipChildren }
        let name = node.name.text
        guard !name.hasPrefix("_") else { return .skipChildren }
        let isStatic = Self.has(node.modifiers, "static") || Self.has(node.modifiers, "class")
        let kind: Rule.Counted.Declaration.Kind
        if !Self.isIdentifier(name) {
            let arity = node.signature.parameterClause.parameters.count
            if Self.has(node.modifiers, "prefix") {
                kind = .prefixOperator
            } else if Self.has(node.modifiers, "postfix") {
                kind = .postfixOperator
            } else if arity == 2 {
                kind = .infixOperator
            } else {
                return .skipChildren
            }
        } else {
            kind = scopes.isEmpty ? .freeFunction : isStatic ? .staticFunction : .instanceFunction
        }
        let (generics, own) = Self.generics(node.genericParameterClause)
        let isMutating = Self.has(node.modifiers, "mutating") || Self.has(node.modifiers, "consuming")
        var refusal = Self.genericRefusal(node.genericParameterClause)
        if refusal == nil, node.signature.effectSpecifiers?.asyncSpecifier != nil { refusal = "async" }
        if refusal == nil { refusal = isolation(node.modifiers, isStatic: isStatic) }
        if refusal == nil, Self.has(node.modifiers, "consuming"), scopes.last?.isNoncopyable == true {
            refusal = "consumes a noncopyable value, which a count cannot call twice"
        }
        if refusal == nil { refusal = Self.parameterRefusal(node.signature.parameterClause) }
        let result = node.signature.returnClause.map { resolved(Self.cleaned($0.type).trimmedDescription) }
        let parameters = parameters(node.signature.parameterClause)
        guard !parameters.contains(where: { Rule.Counted.normalized($0.type) == "Never" }) else { return .skipChildren }
        found.append(
            .init(
                kind: kind,
                owner: owner,
                name: name,
                parameters: parameters,
                result: result,
                throwing: node.signature.effectSpecifiers?.throwsClause != nil,
                generics: generics,
                requirements: requirements + own + Self.requirements(node.genericWhereClause),
                refusal: refusal ?? Self.resultRefusal(result),
                isMutating: isMutating
            )
        )
        return .skipChildren
    }
    override func visitPost(_ node: FunctionDeclSyntax) { functionDepth -= 1 }

    /// Why a member of an actor cannot be called in a count: one isolated to the actor is called with `await`.
    func isolation(_ modifiers: DeclModifierListSyntax, isStatic: Swift.Bool) -> Swift.String? {
        guard scopes.last?.isActor == true, !isStatic, !Self.has(modifiers, "nonisolated") else { return nil }
        return "a member isolated to an actor, called with await"
    }

    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        defer { functionDepth += 1 }
        guard functionDepth == 0, let owner, memberIsPublic(node.modifiers), !Self.hidden(node.attributes) else { return .skipChildren }
        let (generics, own) = Self.generics(node.genericParameterClause)
        var refusal = Self.genericRefusal(node.genericParameterClause)
        if refusal == nil, node.signature.effectSpecifiers?.asyncSpecifier != nil { refusal = "async" }
        if refusal == nil { refusal = Self.parameterRefusal(node.signature.parameterClause) }
        found.append(
            .init(
                kind: .initializer,
                owner: owner,
                name: "init",
                parameters: parameters(node.signature.parameterClause),
                result: owner,
                isOfClass: scopes.last?.isClass ?? false,
                throwing: node.signature.effectSpecifiers?.throwsClause != nil,
                failable: node.optionalMark != nil,
                generics: generics,
                requirements: requirements + own + Self.requirements(node.genericWhereClause),
                refusal: refusal
            )
        )
        return .skipChildren
    }
    override func visitPost(_ node: InitializerDeclSyntax) { functionDepth -= 1 }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0, let owner, memberIsPublic(node.modifiers), !Self.hidden(node.attributes) else { return .skipChildren }
        let isStatic = Self.has(node.modifiers, "static") || Self.has(node.modifiers, "class")
        for binding in node.bindings {
            guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else { continue }
            let name = pattern.identifier.text
            guard !name.hasPrefix("_") else { continue }
            let computed = binding.accessorBlock != nil
            guard computed || isStatic else { continue }
            let declared = binding.typeAnnotation.map { resolved(Self.cleaned($0.type).trimmedDescription) }
            let inferred = binding.initializer.flatMap { Self.inferred($0.value, owner: owner) }
            let result = declared ?? inferred
            var refusal = isolation(node.modifiers, isStatic: isStatic)
            if refusal == nil, let accessors = binding.accessorBlock, Self.effectful(accessors) { refusal = "throws or is async" }
            if refusal == nil, result == nil { refusal = "its type is not written" }
            found.append(
                .init(
                    kind: isStatic ? .staticProperty : .instanceProperty,
                    owner: owner,
                    name: name,
                    parameters: [],
                    result: result,
                    stored: !computed,
                    requirements: requirements,
                    refusal: refusal ?? Self.resultRefusal(result)
                )
            )
        }
        return .skipChildren
    }

    override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0, let owner, let scope = scopes.last, scope.open else { return .skipChildren }
        for element in node.elements {
            let parameters: [Rule.Counted.Parameter] =
                element.parameterClause?.parameters.map { parameter in
                    let label = parameter.firstName?.text
                    return self.parameter(label: label == "_" ? nil : label, type: parameter.type, defaulted: parameter.defaultValue != nil)
                } ?? []
            found.append(
                .init(kind: .enumCase, owner: owner, name: element.name.text, parameters: parameters, result: owner, requirements: requirements)
            )
        }
        return .skipChildren
    }

    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0, scopes.last != nil, memberIsPublic(node.modifiers), !Self.hidden(node.attributes) else { return .skipChildren }
        let isStatic = Self.has(node.modifiers, "static") || Self.has(node.modifiers, "class")
        let (generics, own) = Self.generics(node.genericParameterClause)
        let result = resolved(Self.cleaned(node.returnClause.type).trimmedDescription)
        var refusal = Self.genericRefusal(node.genericParameterClause) ?? isolation(node.modifiers, isStatic: isStatic)
        if refusal == nil, let accessors = node.accessorBlock, Self.effectful(accessors) { refusal = "throws or is async" }
        if refusal == nil { refusal = Self.parameterRefusal(node.parameterClause) }
        let parameters = node.parameterClause.parameters.map { parameter in
            let label = parameter.secondName == nil || parameter.firstName.text == "_" ? nil : parameter.firstName.text
            return self.parameter(label: label, type: parameter.type, defaulted: parameter.defaultValue != nil)
        }
        found.append(
            .init(
                kind: isStatic ? .staticSubscript : .instanceSubscript,
                owner: owner,
                name: "subscript",
                parameters: parameters,
                result: result,
                generics: generics,
                requirements: requirements + own + Self.requirements(node.genericWhereClause),
                refusal: refusal ?? Self.resultRefusal(result)
            )
        )
        return .skipChildren
    }
    override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    static func resultRefusal(_ result: Swift.String?) -> Swift.String? {
        guard let result else { return nil }
        if result == "Never" { return "never returns" }
        if result.hasPrefix("some ") || result.hasPrefix("any ") { return "returns an opaque or existential type" }
        if result.contains("Unsafe") { return "returns an unsafe value" }
        if result.contains("~Copyable") || result.contains("~Escapable") { return "returns a noncopyable value" }
        return nil
    }

    /// `Self` in a member's type, written as the owner.
    func resolved(_ type: Swift.String) -> Swift.String {
        guard let owner, type.contains("Self") else { return type }
        var result = ""
        var word = ""
        for character in type + " " {
            if character.isLetter || character.isNumber || character == "_" {
                word.append(character)
                continue
            }
            result += word == "Self" ? owner : word
            word = ""
            result.append(character)
        }
        return Swift.String(result.dropLast())
    }

    func parameters(_ clause: FunctionParameterClauseSyntax) -> [Rule.Counted.Parameter] {
        clause.parameters.map { parameter in
            let label = parameter.firstName.text
            return self.parameter(label: label == "_" ? nil : label, type: parameter.type, defaulted: parameter.defaultValue != nil)
        }
    }

    /// A parameter of `type`: `inout` is taken off and kept as a flag, and an `@autoclosure` takes a value of its
    /// function's result.
    func parameter(label: Swift.String?, type written: TypeSyntax, defaulted: Swift.Bool) -> Rule.Counted.Parameter {
        var type = written
        var isInout = false
        var autoclosure = false
        while let attributed = type.as(AttributedTypeSyntax.self) {
            if attributed.specifiers.trimmedDescription.contains("inout") { isInout = true }
            if attributed.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "autoclosure" }) {
                autoclosure = true
            }
            type = attributed.baseType
        }
        if autoclosure, let function = type.as(FunctionTypeSyntax.self) {
            return .init(label: label, type: resolved(Self.cleaned(function.returnClause.type).trimmedDescription), defaulted: defaulted)
        }
        return .init(label: label, type: resolved(type.trimmedDescription), defaulted: defaulted, closure: closure(type), isInout: isInout)
    }

    /// The function a parameter of this type takes, through one optional or one pair of parentheses.
    func closure(_ type: TypeSyntax) -> Rule.Counted.Closure? {
        var type = Self.cleaned(type)
        if let optional = type.as(OptionalTypeSyntax.self) { type = Self.cleaned(optional.wrappedType) }
        if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
            type = Self.cleaned(only.type)
        }
        guard let function = type.as(FunctionTypeSyntax.self) else { return nil }
        return .init(arity: function.parameters.count, result: resolved(Self.cleaned(function.returnClause.type).trimmedDescription))
    }

    /// A type without its attributes and its ownership specifiers (`consuming`, `borrowing`, `sending`, `inout`).
    static func cleaned(_ type: TypeSyntax) -> TypeSyntax {
        guard let attributed = type.as(AttributedTypeSyntax.self) else { return type }
        return cleaned(attributed.baseType)
    }

    /// The names of a clause's generic parameters, and what the clause requires of them.
    static func generics(_ clause: GenericParameterClauseSyntax?) -> ([Swift.String], [Rule.Counted.Requirement]) {
        guard let clause else { return ([], []) }
        var names: [Swift.String] = []
        var requirements: [Rule.Counted.Requirement] = []
        for parameter in clause.parameters {
            let name = parameter.name.text
            names.append(name)
            if let inherited = parameter.inheritedType {
                requirements.append(.init(subject: name, protocols: protocols(inherited.trimmedDescription)))
            }
        }
        return (names, requirements)
    }

    /// Why no concrete type can be given: a value generic or a parameter pack.
    static func genericRefusal(_ clause: GenericParameterClauseSyntax?) -> Swift.String? {
        guard let clause else { return nil }
        return clause.parameters.contains { $0.specifier != nil } ? "a value generic or a parameter pack" : nil
    }

    static func requirements(_ clause: GenericWhereClauseSyntax?) -> [Rule.Counted.Requirement] {
        guard let clause else { return [] }
        return clause.requirements.map { element in
            switch element.requirement {
            case .conformanceRequirement(let conformance):
                return .init(subject: conformance.leftType.trimmedDescription, protocols: protocols(conformance.rightType.trimmedDescription))

            case .sameTypeRequirement(let same):
                return .init(subject: same.leftType.trimmedDescription, same: same.rightType.trimmedDescription)

            case .layoutRequirement(let layout):
                return .init(subject: layout.type.trimmedDescription, protocols: [layout.layoutSpecifier.text])
            }
        }
    }

    /// The protocols of a composition `P & Q & ~Copyable`, without suppressions and without `Swift.`.
    static func protocols(_ text: Swift.String) -> [Swift.String] {
        text.split(separator: "&")
            .map { Rule.Counted.normalized(Swift.String($0).trimmed) }
            .filter { !$0.hasPrefix("~") && !$0.isEmpty }
    }

    static func parameterRefusal(_ clause: FunctionParameterClauseSyntax) -> Swift.String? {
        for parameter in clause.parameters {
            if parameter.ellipsis != nil { return "variadic" }
            let type = cleaned(parameter.type).trimmedDescription
            if type.hasPrefix("some ") || type.hasPrefix("any ") { return "takes an opaque or existential value" }
        }
        return nil
    }

    /// The type of `static let x = Owner(...)`, `= .init(...)` or `= Owner.y` when the expression says it.
    static func inferred(_ value: ExprSyntax, owner: Swift.String) -> Swift.String? {
        if let call = value.as(FunctionCallExprSyntax.self) {
            let called = call.calledExpression.trimmedDescription
            if called == ".init" || called == "Self" || called == "Self.init" || called == owner { return owner }
        }
        return nil
    }

    static func effectful(_ block: AccessorBlockSyntax) -> Swift.Bool {
        guard case .accessors(let accessors) = block.accessors else { return false }
        return accessors.contains { $0.effectSpecifiers?.throwsClause != nil || $0.effectSpecifiers?.asyncSpecifier != nil }
    }

    static func has(_ modifiers: DeclModifierListSyntax, _ name: Swift.String) -> Swift.Bool {
        modifiers.contains { $0.name.text == name }
    }

    static func isPublic(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
        modifiers.contains { ($0.name.text == "public" || $0.name.text == "open") && $0.detail == nil }
    }

    static func isPrivate(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
        modifiers.contains { ["private", "fileprivate", "internal", "package"].contains($0.name.text) }
    }

    static func hasAccess(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
        modifiers.contains { ["private", "fileprivate", "internal", "package", "public", "open"].contains($0.name.text) && $0.detail == nil }
    }

    static func isIdentifier(_ name: Swift.String) -> Swift.Bool {
        guard let first = name.first else { return false }
        return first == "`" || first == "_" || first.isLetter
    }

    /// Whether the attributes keep a declaration out: deprecated, unavailable, or SPI.
    static func hidden(_ attributes: AttributeListSyntax) -> Swift.Bool {
        for element in attributes {
            guard let attribute = element.as(AttributeSyntax.self) else { continue }
            let name = attribute.attributeName.trimmedDescription
            if name == "_spi" || name == "_disfavoredOverload" { return true }
            if name == "available" {
                let text = attribute.arguments?.trimmedDescription ?? ""
                if text.contains("deprecated") || text.contains("unavailable") || text.contains("obsoleted") { return true }
            }
        }
        return false
    }
}

extension Swift.String {
    fileprivate var trimmed: Swift.String {
        Swift.String(self.drop { $0.isWhitespace }.reversed().drop { $0.isWhitespace }.reversed())
    }
}
