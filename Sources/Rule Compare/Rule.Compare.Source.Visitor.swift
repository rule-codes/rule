#if Command
    import Rule
    import SwiftSyntax

    extension Rule.Compare.Source {
        final class Visitor: SyntaxVisitor {
            let converter: SourceLocationConverter
            var owner: [Swift.String] = []
            var found: [Rule.Compare.Declaration] = []

            init(converter: SourceLocationConverter) {
                self.converter = converter
                super.init(viewMode: .sourceAccurate)
            }

            private func open(_ name: Swift.String) -> SyntaxVisitorContinueKind {
                owner.append(contentsOf: Self.path(name))
                return .visitChildren
            }

            private func close(_ name: Swift.String) {
                owner.removeLast(Self.path(name).count)
            }

            static func path(_ name: Swift.String) -> [Swift.String] {
                var parts: [Swift.String] = [""]
                var depth = 0
                var quoted = false
                for character in name {
                    switch character {
                    case "`": quoted.toggle()
                    case "<": depth += 1
                    case ">": depth -= 1
                    case "." where depth == 0 && !quoted: parts.append("")

                    default:
                        if depth == 0, !character.isWhitespace || quoted { parts[parts.index(before: parts.endIndex)].append(character) }
                    }
                }
                return parts.filter { !$0.isEmpty }
            }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { open(node.name.text) }
            override func visitPost(_ node: StructDeclSyntax) { close(node.name.text) }
            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { open(node.name.text) }
            override func visitPost(_ node: ClassDeclSyntax) { close(node.name.text) }
            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { open(node.name.text) }
            override func visitPost(_ node: EnumDeclSyntax) { close(node.name.text) }
            override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { open(node.name.text) }
            override func visitPost(_ node: ActorDeclSyntax) { close(node.name.text) }
            override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { open(node.name.text) }
            override func visitPost(_ node: ProtocolDeclSyntax) { close(node.name.text) }
            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
                open(node.extendedType.trimmedDescription)
            }
            override func visitPost(_ node: ExtensionDeclSyntax) { close(node.extendedType.trimmedDescription) }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                add(
                    name: node.name.text,
                    parameters: node.signature.parameterClause.parameters,
                    result: node.signature.returnClause?.type.trimmedDescription ?? "",
                    kind: .function,
                    at: Syntax(node.name),
                    body: node.body.map { Syntax($0.statements) }
                )
                return .skipChildren
            }

            override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
                add(
                    name: "init",
                    parameters: node.signature.parameterClause.parameters,
                    result: owner.joined(separator: "."),
                    kind: .initializer,
                    at: Syntax(node.initKeyword),
                    body: node.body.map { Syntax($0.statements) }
                )
                return .skipChildren
            }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                for binding in node.bindings {
                    guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self), let block = binding.accessorBlock else {
                        continue
                    }
                    let body: Syntax? =
                        switch block.accessors {
                        case .getter(let statements): Syntax(statements)

                        case .accessors(let accessors):
                            accessors.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }?.body
                                .map { Syntax($0.statements) }
                        }
                    add(
                        name: pattern.identifier.text,
                        parameters: [],
                        result: binding.typeAnnotation?.type.trimmedDescription ?? "",
                        kind: .property,
                        at: Syntax(pattern),
                        body: body
                    )
                }
                return .skipChildren
            }

            private func add(
                name: Swift.String,
                parameters: FunctionParameterListSyntax,
                result: Swift.String,
                kind: Rule.Compare.Declaration.Kind,
                at node: Syntax,
                body: Syntax?
            ) {
                guard let body else { return }
                let length = body.trimmedDescription.split(whereSeparator: \.isNewline).count { line in
                    let text = line.drop(while: \.isWhitespace)
                    return !text.isEmpty && !text.hasPrefix("//")
                }
                let reading = Rule.Compare.Source.Reading(viewMode: .sourceAccurate)
                reading.walk(body)
                found.append(
                    .init(
                        owner: owner,
                        name: name.filter { $0 != "`" },
                        labels: parameters.map { $0.firstName.text },
                        types: parameters.map { $0.type.trimmedDescription },
                        result: result,
                        kind: kind,
                        line: converter.location(for: node.positionAfterSkippingLeadingTrivia).line,
                        length: length,
                        references: reading.found
                    )
                )
            }
        }
    }
#endif
