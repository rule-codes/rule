#if Command
    internal import Product_Macro
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Source.Surface.Walker {
        @Memberwise
        struct Shape {
            let text: Swift.String
            let parts: [Syntax]
        }
    }

    extension Rule.Source.Surface.Walker {
        static func shapes(of decl: DeclSyntax) -> [Shape] {
            if let function = decl.as(FunctionDeclSyntax.self) {
                return [
                    shape(
                        "func \(function.name.text)",
                        generics: function.genericParameterClause,
                        signature: function.signature,
                        requirements: function.genericWhereClause
                    )
                ]
            }
            if let initializer = decl.as(InitializerDeclSyntax.self) {
                return [
                    shape(
                        "init \(initializer.optionalMark?.text ?? "")",
                        generics: initializer.genericParameterClause,
                        signature: initializer.signature,
                        requirements: initializer.genericWhereClause
                    )
                ]
            }
            if let subscripted = decl.as(SubscriptDeclSyntax.self) {
                let thrown = effects(subscripted.accessorBlock)
                let parts = [
                    subscripted.genericParameterClause.map(Syntax.init), Syntax(subscripted.parameterClause),
                    Syntax(subscripted.returnClause), subscripted.genericWhereClause.map(Syntax.init),
                ].compactMap { $0 }
                let text = "subscript \(parameters(subscripted.parameterClause)) \(normalized(subscripted.returnClause))"
                return [.init(text: text + thrown.text, parts: parts + thrown.parts)]
            }
            if let variable = decl.as(VariableDeclSyntax.self) {
                return variable.bindings.map { binding in
                    let type = binding.typeAnnotation.map { normalized($0.type) } ?? ""
                    let thrown = effects(binding.accessorBlock)
                    return .init(
                        text: "var \(normalized(binding.pattern)) \(type)\(thrown.text)",
                        parts: [binding.typeAnnotation.map(Syntax.init)].compactMap { $0 } + thrown.parts
                    )
                }
            }
            if let cases = decl.as(EnumCaseDeclSyntax.self) {
                return cases.elements.map { element in
                    let values = element.parameterClause.map { normalized($0) } ?? ""
                    return .init(
                        text: "case \(element.name.text) \(values)",
                        parts: [element.parameterClause.map(Syntax.init)].compactMap { $0 }
                    )
                }
            }
            if let alias = decl.as(TypeAliasDeclSyntax.self) {
                let parts = [
                    alias.genericParameterClause.map(Syntax.init), Syntax(alias.initializer),
                    alias.genericWhereClause.map(Syntax.init),
                ].compactMap { $0 }
                return [.init(text: "typealias \(alias.name.text) \(normalized(alias.initializer.value))", parts: parts)]
            }
            guard let group = decl.asProtocol((any DeclGroupSyntax).self) else { return [] }
            let generics = decl.asProtocol((any WithGenericParametersSyntax).self)
            let parts = [
                generics?.genericParameterClause.map(Syntax.init), group.inheritanceClause.map(Syntax.init),
                group.genericWhereClause.map(Syntax.init),
            ].compactMap { $0 }
            return [.init(text: "type \(name(of: decl))", parts: parts)]
        }

        private static func effects(_ block: AccessorBlockSyntax?) -> Shape {
            guard case .accessors(let accessors)? = block?.accessors else { return .init(text: "", parts: []) }
            var text = ""
            var parts: [Syntax] = []
            for accessor in accessors {
                guard let specifiers = accessor.effectSpecifiers else { continue }
                text += " \(accessor.accessorSpecifier.text) \(normalized(specifiers))"
                parts.append(Syntax(specifiers))
            }
            return .init(text: text, parts: parts)
        }

        private static func shape(
            _ head: Swift.String,
            generics: GenericParameterClauseSyntax?,
            signature: FunctionSignatureSyntax,
            requirements: GenericWhereClauseSyntax?
        ) -> Shape {
            let text = [
                head,
                generics.map { normalized($0) } ?? "",
                parameters(signature.parameterClause),
                signature.effectSpecifiers.map { normalized($0) } ?? "",
                signature.returnClause.map { normalized($0) } ?? "",
            ].joined(separator: " ")
            let parts = [generics.map(Syntax.init), Syntax(signature), requirements.map(Syntax.init)].compactMap { $0 }
            return .init(text: text, parts: parts)
        }

        private static func parameters(_ clause: FunctionParameterClauseSyntax) -> Swift.String {
            clause.parameters
                .map { "\($0.firstName.text): \(normalized($0.type))\($0.ellipsis?.text ?? "")" }
                .joined(separator: ", ")
        }
    }
#endif
