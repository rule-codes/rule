#if Command
    internal import Git
    internal import Rule
    import Rule_Coverage
    import SwiftSyntax

    extension Rule.Laws {
        final class Visitor: SyntaxVisitor {
            typealias Found = (function: Function, references: [Reference], owner: [Swift.String])
            typealias Declared = (path: [Swift.String], line: Swift.Int, isOpen: Swift.Bool)
            typealias Alias = (path: [Swift.String], targets: [Reference], isPublic: Swift.Bool)
            typealias Bound = (path: [Swift.String], references: [Reference])

            let file: Git.Path
            let isSupport: Swift.Bool
            let converter: SourceLocationConverter
            var functions: [Found] = []
            var protocols: [Declared] = []
            var aliases: [Alias] = []
            var bounds: [Bound] = []
            var scopes: [Scope] = []

            init(file: Git.Path, isSupport: Swift.Bool, tree: SourceFileSyntax) {
                self.file = file
                self.isSupport = isSupport
                self.converter = SourceLocationConverter(fileName: file.rawValue, tree: tree)
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
                let path = Self.path(of: node.extendedType) ?? [node.extendedType.trimmedDescription]
                scopes.append(
                    .init(
                        text: node.extendedType.trimmedDescription,
                        path: path,
                        references: Self.references(in: node.genericWhereClause, scope: path),
                        isPublic: Self.isPublic(node.modifiers),
                        isHidden: Self.isHidden(node.attributes)
                    )
                )
                return .visitChildren
            }

            override func visitPost(_ node: ExtensionDeclSyntax) { scopes.removeLast() }

            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
                open(node.name, node.genericParameterClause, node.genericWhereClause, node.attributes)
            }

            override func visitPost(_ node: EnumDeclSyntax) { scopes.removeLast() }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
                open(node.name, node.genericParameterClause, node.genericWhereClause, node.attributes)
            }

            override func visitPost(_ node: StructDeclSyntax) { scopes.removeLast() }

            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
                open(node.name, node.genericParameterClause, node.genericWhereClause, node.attributes)
            }

            override func visitPost(_ node: ClassDeclSyntax) { scopes.removeLast() }

            override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
                open(node.name, node.genericParameterClause, node.genericWhereClause, node.attributes)
            }

            override func visitPost(_ node: ActorDeclSyntax) { scopes.removeLast() }

            override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
                let isHidden = Self.isHidden(node.attributes) || scopes.contains(where: \.isHidden)
                protocols.append((path + [Self.plain(node.name)], line(of: Syntax(node.name)), isShown(node.modifiers) && !isHidden))
                return .skipChildren
            }

            override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
                aliases.append((path + [Self.plain(node.name)], Self.references(in: node.initializer.value, scope: path), isShown(node.modifiers)))
                return .skipChildren
            }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                if isSupport, node.parent?.is(MemberBlockItemSyntax.self) == true {
                    bounds.append((path, node.bindings.flatMap { Self.references(in: $0.typeAnnotation, scope: path) }))
                }
                return .visitChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                let isStatic = node.modifiers.contains { $0.name.tokenKind == .keyword(.static) }
                let result = node.signature.returnClause?.type.trimmedDescription ?? ""
                let inLaws = scopes.last.map { $0.text == "Laws" || $0.text.hasSuffix(".Laws") } ?? false
                let violations = result.contains("Violation")
                let boolean = isStatic && inLaws && (result == "Bool" || result == "Swift.Bool")
                if Self.isPublic(node.modifiers), violations || boolean {
                    let labels = node.signature.parameterClause.parameters.map { "\($0.firstName.text):" }.joined()
                    let body = node.body.map { converter.location(for: $0.leftBrace.positionAfterSkippingLeadingTrivia) }
                    let function = Function(
                        name: (scopes.map(\.text) + ["\(node.name.text)(\(labels))"]).joined(separator: "."),
                        file: file,
                        line: line(of: Syntax(node.name)),
                        body: body.map { .init(line: $0.line, column: $0.column) }
                    )
                    let references =
                        Self.references(in: node.genericParameterClause, scope: path)
                        + Self.references(in: node.signature.parameterClause, scope: path)
                        + Self.references(in: node.genericWhereClause, scope: path)
                        + scopes.flatMap(\.references)
                    functions.append((function, references, path))
                }
                return .visitChildren
            }
        }
    }
#endif
