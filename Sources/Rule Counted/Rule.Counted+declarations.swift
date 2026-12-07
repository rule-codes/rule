public import Rule_Model
import SwiftParser
import SwiftSyntax

extension Rule.Counted {
    /// The public declarations of one source file that a counted call could be written for, refused ones included.
    ///
    /// Members of a public type, of an extension, and top-level functions are read. A member is public when it is
    /// marked `public` or `open`, or when it is unmarked in a `public extension`. Deprecated, unavailable, `@_spi` and
    /// underscored declarations, protocol requirements, stored properties and `mutating` functions are left out.
    public static func declarations(in text: Swift.String) -> [Declaration] {
        let reader = Reader(viewMode: .sourceAccurate)
        reader.walk(Parser.parse(source: text))
        return reader.found
    }
}

private final class Reader: SyntaxVisitor {
    /// An enclosing type or extension: its name as written, whether its members can be public, whether it is generic,
    /// and whether it is a class.
    struct Scope {
        let name: Swift.String
        let open: Swift.Bool
        let defaultPublic: Swift.Bool
        let generic: Swift.Bool
        let isClass: Swift.Bool
    }

    var scopes: [Scope] = []
    var found: [Rule.Counted.Declaration] = []
    var protocolDepth = 0
    var functionDepth = 0

    var owner: Swift.String? {
        guard !scopes.isEmpty else { return nil }
        return scopes.map(\.name).joined(separator: ".")
    }

    func push(name: Swift.String, modifiers: DeclModifierListSyntax, attributes: AttributeListSyntax, generic: Swift.Bool, isClass: Swift.Bool = false) {
        let visible = Self.isPublic(modifiers) && !Self.hidden(attributes) && !name.hasPrefix("_")
        let enclosing = scopes.last?.open ?? true
        scopes.append(.init(name: name, open: visible && enclosing, defaultPublic: false, generic: generic || (scopes.last?.generic ?? false), isClass: isClass))
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(name: node.name.text, modifiers: node.modifiers, attributes: node.attributes, generic: node.genericParameterClause != nil)
        return .visitChildren
    }
    override func visitPost(_ node: StructDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(name: node.name.text, modifiers: node.modifiers, attributes: node.attributes, generic: node.genericParameterClause != nil)
        return .visitChildren
    }
    override func visitPost(_ node: EnumDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0 else { return .skipChildren }
        push(name: node.name.text, modifiers: node.modifiers, attributes: node.attributes, generic: node.genericParameterClause != nil, isClass: true)
        return .visitChildren
    }
    override func visitPost(_ node: ClassDeclSyntax) { if functionDepth == 0 { scopes.removeLast() } }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0, scopes.isEmpty else { return .skipChildren }
        let name = node.extendedType.trimmedDescription
        let constrained = node.genericWhereClause != nil
        scopes.append(
            .init(
                name: name,
                open: !Self.hidden(node.attributes) && !Self.isPrivate(node.modifiers),
                defaultPublic: Self.isPublic(node.modifiers),
                generic: constrained || name.contains("<"),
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
        guard !name.hasPrefix("_"), node.name.tokenKind != .binaryOperator(name), Self.isIdentifier(name) else {
            return .skipChildren
        }
        let isStatic = Self.has(node.modifiers, "static") || Self.has(node.modifiers, "class")
        let kind: Rule.Counted.Declaration.Kind =
            if scopes.isEmpty { .freeFunction } else if isStatic { .staticFunction } else { .instanceFunction }
        var refusal = refusal(generic: node.genericParameterClause != nil || node.genericWhereClause != nil, effects: node.signature.effectSpecifiers)
        let throwing = node.signature.effectSpecifiers?.throwsClause != nil
        if refusal == nil, Self.has(node.modifiers, "mutating") || Self.has(node.modifiers, "consuming") { refusal = "mutating or consuming" }
        let parameters = Self.parameters(node.signature.parameterClause)
        if refusal == nil { refusal = Self.parameterRefusal(node.signature.parameterClause) }
        let result = node.signature.returnClause.map { resolved($0.type.trimmedDescription) }
        found.append(
            .init(
                kind: kind,
                owner: owner,
                name: name,
                parameters: parameters,
                result: result,
                throwing: throwing,
                refusal: refusal ?? resultRefusal(result)
            )
        )
        return .skipChildren
    }
    override func visitPost(_ node: FunctionDeclSyntax) { functionDepth -= 1 }

    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        defer { functionDepth += 1 }
        guard functionDepth == 0, let owner, memberIsPublic(node.modifiers), !Self.hidden(node.attributes) else { return .skipChildren }
        var refusal = refusal(generic: node.genericParameterClause != nil || node.genericWhereClause != nil, effects: node.signature.effectSpecifiers)
        if refusal == nil { refusal = Self.parameterRefusal(node.signature.parameterClause) }
        found.append(
            .init(
                kind: .initializer,
                owner: owner,
                name: "init",
                parameters: Self.parameters(node.signature.parameterClause),
                result: owner,
                isOfClass: scopes.last?.isClass ?? false,
                throwing: node.signature.effectSpecifiers?.throwsClause != nil,
                failable: node.optionalMark != nil,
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
            let declared = binding.typeAnnotation.map { resolved($0.type.trimmedDescription) }
            let inferred = binding.initializer.flatMap { Self.inferred($0.value, owner: owner) }
            let result = declared ?? inferred
            var refusal: Swift.String? = scopes.last?.generic == true ? "in a generic type" : nil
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
                    refusal: refusal ?? resultRefusal(result)
                )
            )
        }
        return .skipChildren
    }

    override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionDepth == 0, let owner, let scope = scopes.last, scope.open else { return .skipChildren }
        for element in node.elements where element.parameterClause == nil {
            found.append(
                .init(
                    kind: .enumCase,
                    owner: owner,
                    name: element.name.text,
                    parameters: [],
                    result: owner,
                    refusal: scope.generic ? "in a generic type" : nil
                )
            )
        }
        return .skipChildren
    }

    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    func refusal(generic: Swift.Bool, effects: FunctionEffectSpecifiersSyntax?) -> Swift.String? {
        if generic || scopes.last?.generic == true { return "generic" }
        if effects?.asyncSpecifier != nil { return "async" }
        return nil
    }

    func resultRefusal(_ result: Swift.String?) -> Swift.String? {
        guard let result else { return "returns nothing" }
        if result == "Void" || result == "()" || result == "Never" { return "returns nothing" }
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

    static func parameters(_ clause: FunctionParameterClauseSyntax) -> [Rule.Counted.Parameter] {
        clause.parameters.map { parameter in
            let label = parameter.firstName.text
            return .init(
                label: label == "_" ? nil : label,
                type: parameter.type.trimmedDescription,
                defaulted: parameter.defaultValue != nil
            )
        }
    }

    static func parameterRefusal(_ clause: FunctionParameterClauseSyntax) -> Swift.String? {
        for parameter in clause.parameters {
            if parameter.ellipsis != nil { return "variadic" }
            let type = parameter.type.trimmedDescription
            if type.hasPrefix("inout ") || type.contains("inout") { return "takes inout" }
            if type.contains("->") { return "takes a closure" }
            if type.hasPrefix("some ") || type.hasPrefix("any ") || type.contains("borrowing") || type.contains("consuming") {
                return "takes an opaque, existential or ownership-annotated value"
            }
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
