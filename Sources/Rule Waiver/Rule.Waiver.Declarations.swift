#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Waiver {
        final class Declarations: SyntaxVisitor {
            var types: [Swift.String: [Swift.String]] = [:]
            var functions: Swift.Set<Swift.String> = []

            private func type(_ node: some SyntaxProtocol) -> SyntaxVisitorContinueKind {
                types[Rule.Waiver.path(of: Syntax(node)), default: []].append(node.trimmedDescription)
                return .visitChildren
            }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { type(node) }
            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { type(node) }
            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { type(node) }
            override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { type(node) }
            override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { type(node) }
            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind { type(node) }

            override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
                if Rule.Waiver.opts(node.initializer.value, functions: []) { functions.insert(node.name.text) }
                return .visitChildren
            }
        }

        static func path(of node: Syntax) -> Swift.String {
            var parts: [Swift.String] = []
            var current: Syntax? = node
            while let candidate = current {
                if let written = candidate.as(ExtensionDeclSyntax.self) {
                    parts.append(plain(written.extendedType.trimmedDescription))
                } else if candidate.asProtocol((any DeclGroupSyntax).self) != nil,
                    let named = candidate.asProtocol((any NamedDeclSyntax).self)
                {
                    parts.append(plain(named.name.text))
                }
                current = candidate.parent
            }
            return parts.reversed().joined(separator: ".")
        }

        static func plain(_ written: Swift.String) -> Swift.String {
            var depth = 0
            var result = ""
            for character in written where character != "`" {
                if character == "<" { depth += 1 } else if character == ">" { depth -= 1 } else if depth == 0 { result.append(character) }
            }
            return result
        }

        static func opts(_ type: TypeSyntax, functions: Swift.Set<Swift.String>) -> Swift.Bool {
            if type.is(FunctionTypeSyntax.self) { return true }
            if let attributed = type.as(AttributedTypeSyntax.self) {
                let written = attributed.attributes.trimmedDescription
                if written.contains("convention(c)") || written.contains("convention(thin)") { return false }
                return written.contains("Sendable") || opts(attributed.baseType, functions: functions)
            }
            if let tuple = type.as(TupleTypeSyntax.self) {
                return tuple.elements.count == 1 && tuple.elements.first.map { opts($0.type, functions: functions) } == true
            }
            if let optional = type.as(OptionalTypeSyntax.self) { return opts(optional.wrappedType, functions: functions) }
            if let optional = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                return opts(optional.wrappedType, functions: functions)
            }
            if let existential = type.as(SomeOrAnyTypeSyntax.self) { return opts(existential.constraint, functions: functions) }
            if let composition = type.as(CompositionTypeSyntax.self) {
                return composition.elements.contains { opts($0.type, functions: functions) }
            }
            if let metatype = type.as(MetatypeTypeSyntax.self) { return opts(metatype.baseType, functions: functions) }
            let name: Swift.String
            let arguments: GenericArgumentClauseSyntax?
            if let identifier = type.as(IdentifierTypeSyntax.self) {
                (name, arguments) = (identifier.name.text, identifier.genericArgumentClause)
            } else if let member = type.as(MemberTypeSyntax.self) {
                (name, arguments) = (member.name.text, member.genericArgumentClause)
            } else {
                return false
            }
            if name == "Sendable" || functions.contains(name) { return true }
            guard name == "Optional", let first = arguments?.arguments.first?.argument.as(TypeSyntax.self) else { return false }
            return opts(first, functions: functions)
        }
    }
#endif
