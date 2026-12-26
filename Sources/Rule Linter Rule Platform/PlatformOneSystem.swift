#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum PlatformOneSystem {}

    extension PlatformOneSystem {
        internal static func found(
            in tree: SourceFileSyntax
        ) -> [(node: Syntax, name: Swift::String, condition: Swift::String)] {
            var found: [(node: Syntax, name: Swift::String, condition: Swift::String)] = []
            for node in Lint.Syntax.collect(IfConfigDeclSyntax.self, in: tree) {
                let clauses = node.clauses.map { clause in
                    (condition: clause.condition, declarations: platformDeclarations(in: clause))
                }
                for (index, clause) in clauses.enumerated() {
                    guard let condition = clause.condition, platformSystem(of: condition) != nil else { continue }
                    var elsewhere: Swift::Set<Swift::String> = []
                    for (other, peer) in clauses.enumerated() where other != index {
                        elsewhere.formUnion(peer.declarations.map(\.identity))
                    }
                    for declaration in clause.declarations where declaration.exposed && !declaration.sourced {
                        guard !elsewhere.contains(declaration.identity) else { continue }
                        found.append((declaration.node, declaration.name, condition.trimmedDescription))
                    }
                }
            }
            return found
        }
    }

    internal func platformSystem(of condition: ExprSyntax) -> Swift::String? {
        var systems: Swift::Set<Swift::String> = []
        let negated = condition.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .prefixOperator("!") }
        for call in platformCalls(in: condition) {
            guard let system = platformSystems[call.name]?[call.argument] else { return nil }
            systems.insert(system)
        }
        guard !negated, systems.count == 1 else { return nil }
        return systems.first
    }

    private let platformSystems: [Swift::String: [Swift::String: Swift::String]] = [
        "os": [
            "macOS": "Darwin", "iOS": "Darwin", "tvOS": "Darwin", "watchOS": "Darwin", "visionOS": "Darwin",
            "Linux": "Linux", "Android": "Linux", "Windows": "Windows", "FreeBSD": "FreeBSD", "OpenBSD": "OpenBSD",
            "WASI": "WASI",
        ],
        "canImport": [
            "Darwin": "Darwin", "Glibc": "Linux", "Musl": "Linux", "Bionic": "Linux", "Android": "Linux",
            "WinSDK": "Windows", "ucrt": "Windows", "WASILibc": "WASI",
        ],
    ]

    private func platformCalls(in condition: ExprSyntax) -> [(name: Swift::String, argument: Swift::String)] {
        var calls: [(name: Swift::String, argument: Swift::String)] = []
        for node in platformDescendants(of: Syntax(condition)) {
            guard let call = node.as(FunctionCallExprSyntax.self),
                let callee = call.calledExpression.as(DeclReferenceExprSyntax.self),
                callee.baseName.text == "os" || callee.baseName.text == "canImport",
                let argument = call.arguments.first?.expression.trimmedDescription
            else { continue }
            calls.append((callee.baseName.text, argument))
        }
        return calls
    }

    private func platformDescendants(of node: Syntax) -> [Syntax] {
        var all: [Syntax] = [node]
        for child in node.children(viewMode: .sourceAccurate) { all += platformDescendants(of: child) }
        return all
    }

    internal func platformDeclarations(in clause: IfConfigClauseSyntax) -> [`Platform Declaration`] {
        var declarations: [`Platform Declaration`] = []
        switch clause.elements {
        case .statements(let items):
            for item in items { platformCollect(Syntax(item.item), enclosing: "", exposed: false, sourced: false, into: &declarations) }

        case .decls(let members):
            for member in members { platformCollect(Syntax(member.decl), enclosing: "", exposed: false, sourced: false, into: &declarations) }

        default:
            break
        }
        return declarations
    }

    private func platformCollect(
        _ node: Syntax,
        enclosing prefix: Swift::String,
        exposed enclosing: Swift::Bool,
        sourced enclosingSource: Swift::Bool,
        into declarations: inout [`Platform Declaration`]
    ) {
        let sourced = enclosingSource || platformSource(in: node.leadingTrivia)
        if let decl = node.as(ExtensionDeclSyntax.self) {
            let public_ = Lint.Visibility.isDeclared(minimum: .public, in: decl.modifiers)
            let inner = prefix + decl.extendedType.trimmedDescription + "."
            for member in decl.memberBlock.members {
                platformCollect(Syntax(member.decl), enclosing: inner, exposed: public_, sourced: sourced, into: &declarations)
            }
            return
        }
        guard let (name, identity, modifiers) = platformShape(of: node) else { return }
        let exposed = !platformIsHidden(modifiers) && (enclosing || Lint.Visibility.isDeclared(minimum: .public, in: modifiers, orExtensionAround: node))
        declarations.append(.init(node: node, name: name, identity: prefix + identity, exposed: exposed, sourced: sourced))
    }

    private func platformShape(
        of node: Syntax
    ) -> (name: Swift::String, identity: Swift::String, modifiers: DeclModifierListSyntax)? {
        if let decl = node.as(FunctionDeclSyntax.self) {
            let labels = decl.signature.parameterClause.parameters.map { $0.firstName.text + ":" }.joined()
            let name = decl.name.text + "(" + labels + ")"
            return (name, "func " + name, decl.modifiers)
        }
        if let decl = node.as(InitializerDeclSyntax.self) {
            let labels = decl.signature.parameterClause.parameters.map { $0.firstName.text + ":" }.joined()
            let name = "init" + (decl.optionalMark?.text ?? "") + "(" + labels + ")"
            return (name, name, decl.modifiers)
        }
        if let decl = node.as(VariableDeclSyntax.self) {
            let names = decl.bindings.map { $0.pattern.trimmedDescription }.joined(separator: ", ")
            return (names, "var " + names, decl.modifiers)
        }
        if let decl = node.as(SubscriptDeclSyntax.self) {
            let labels = decl.parameterClause.parameters.map { $0.firstName.text + ":" }.joined()
            return ("subscript(" + labels + ")", "subscript(" + labels + ")", decl.modifiers)
        }
        if let decl = node.as(TypeAliasDeclSyntax.self) {
            return (decl.name.text, "type " + decl.name.text, decl.modifiers)
        }
        if let decl = node.as(StructDeclSyntax.self) {
            return (decl.name.text, "type " + decl.name.text, decl.modifiers)
        }
        if let decl = node.as(EnumDeclSyntax.self) {
            return (decl.name.text, "type " + decl.name.text, decl.modifiers)
        }
        if let decl = node.as(ClassDeclSyntax.self) {
            return (decl.name.text, "type " + decl.name.text, decl.modifiers)
        }
        if let decl = node.as(EnumCaseDeclSyntax.self) {
            let names = decl.elements.map(\.name.text).joined(separator: ", ")
            return (names, "case " + names, decl.modifiers)
        }
        return nil
    }

    private func platformIsHidden(_ modifiers: DeclModifierListSyntax) -> Swift::Bool {
        modifiers.contains { modifier in
            switch modifier.name.tokenKind {
            case .keyword(.private), .keyword(.fileprivate), .keyword(.internal), .keyword(.package): true
            default: false
            }
        }
    }

    internal func platformSource(in trivia: Trivia) -> Swift::Bool {
        for piece in trivia {
            guard case .lineComment(let text) = piece else { continue }
            let body = text.drop { $0 == "/" }.drop { $0 == " " }
            guard body.hasPrefix("SOURCE:") else { continue }
            return !body.dropFirst("SOURCE:".count).allSatisfy { $0 == " " }
        }
        return false
    }
#endif
