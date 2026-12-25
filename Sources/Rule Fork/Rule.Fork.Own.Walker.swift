#if Command
    internal import Path
    import Rule
    internal import SwiftSyntax

    extension Rule.Fork.Own {
        struct Walker {
            let path: Path::Path
            let converter: SourceLocationConverter
            var declarations: [Rule.Fork.Own.Declaration] = []

            init(path: Path::Path, converter: SourceLocationConverter) {
                self.path = path
                self.converter = converter
            }
        }
    }

    extension Rule.Fork.Own.Walker {
        mutating func walk(_ items: CodeBlockItemListSyntax, in scope: Swift.String = "") {
            for item in items {
                if let decl = item.item.as(DeclSyntax.self) { visit(decl, in: scope) }
            }
        }

        mutating func walk(_ items: MemberBlockItemListSyntax, in scope: Swift.String) {
            for item in items { visit(item.decl, in: scope) }
        }

        mutating func visit(_ decl: DeclSyntax, in scope: Swift.String) {
            if decl.is(ImportDeclSyntax.self) || decl.is(TypeAliasDeclSyntax.self) { return }
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    switch clause.elements {
                    case .statements(let items): walk(items, in: scope)
                    case .decls(let items): walk(items, in: scope)
                    default: break
                    }
                }
                return
            }
            if let extended = decl.as(ExtensionDeclSyntax.self) {
                walk(extended.memberBlock.members, in: extended.extendedType.trimmedDescription)
                return
            }
            if let type = decl.asProtocol((any DeclGroupSyntax).self), !decl.is(ProtocolDeclSyntax.self) {
                let name = Self.name(of: decl, in: scope)
                let start = line(decl.positionAfterSkippingLeadingTrivia)
                let open = line(type.memberBlock.leftBrace.positionAfterSkippingLeadingTrivia)
                let close = line(type.memberBlock.rightBrace.positionAfterSkippingLeadingTrivia)
                keep(name, at: start, lines: open - start + 1 + (close > open ? 1 : 0))
                walk(type.memberBlock.members, in: Self.qualified(Self.identifier(of: decl), in: scope))
                return
            }
            if Self.forwards(decl) { return }
            let start = line(decl.positionAfterSkippingLeadingTrivia)
            keep(Self.name(of: decl, in: scope), at: start, lines: line(decl.endPositionBeforeTrailingTrivia) - start + 1)
        }

        private mutating func keep(_ name: Swift.String, at start: Swift.Int, lines: Swift.Int) {
            declarations.append(.init(path: path.string, line: start, name: name, lines: lines))
        }

        private func line(_ position: AbsolutePosition) -> Swift.Int {
            converter.location(for: position).line
        }
    }

    extension Rule.Fork.Own.Walker {
        static func qualified(_ name: Swift.String, in scope: Swift.String) -> Swift.String {
            scope.isEmpty ? name : name.isEmpty ? scope : "\(scope).\(name)"
        }

        static func identifier(of decl: DeclSyntax) -> Swift.String {
            if let named = decl.asProtocol((any NamedDeclSyntax).self) { return named.name.text }
            if let variable = decl.as(VariableDeclSyntax.self) {
                return variable.bindings.map { $0.pattern.trimmedDescription }.joined(separator: ", ")
            }
            if decl.is(InitializerDeclSyntax.self) { return "init" }
            if decl.is(DeinitializerDeclSyntax.self) { return "deinit" }
            if decl.is(SubscriptDeclSyntax.self) { return "subscript" }
            if let cases = decl.as(EnumCaseDeclSyntax.self) {
                return cases.elements.map(\.name.text).joined(separator: ", ")
            }
            if let macro = decl.as(MacroExpansionDeclSyntax.self) { return "#\(macro.macroName.text)" }
            return ""
        }

        static func keyword(of decl: DeclSyntax) -> Swift.String {
            switch decl.kind {
            case .structDecl: "struct"
            case .classDecl: "class"
            case .enumDecl: "enum"
            case .actorDecl: "actor"
            case .protocolDecl: "protocol"
            case .functionDecl: "func"
            case .initializerDecl: "init"
            case .deinitializerDecl: "deinit"
            case .subscriptDecl: "subscript"
            case .enumCaseDecl: "case"
            case .associatedTypeDecl: "associatedtype"
            case .macroDecl: "macro"
            case .macroExpansionDecl: "macro expansion"
            case .operatorDecl: "operator"
            case .precedenceGroupDecl: "precedencegroup"
            case .variableDecl: decl.as(VariableDeclSyntax.self)?.bindingSpecifier.text ?? "var"
            default: "declaration"
            }
        }

        static func name(of decl: DeclSyntax, in scope: Swift.String) -> Swift.String {
            let keyword = keyword(of: decl)
            let identifier = identifier(of: decl)
            let qualified = qualified(identifier == keyword ? "" : identifier, in: scope)
            return qualified.isEmpty ? keyword : identifier == keyword ? "\(keyword) \(qualified).\(keyword)" : "\(keyword) \(qualified)"
        }
    }

    extension Rule.Fork.Own.Walker {
        static func forwards(_ decl: DeclSyntax) -> Swift.Bool {
            if let function = decl.as(FunctionDeclSyntax.self) {
                return function.body.map { forwards($0.statements) } ?? false
            }
            if let initializer = decl.as(InitializerDeclSyntax.self) {
                return initializer.body.map { forwards($0.statements) } ?? false
            }
            if let subscripted = decl.as(SubscriptDeclSyntax.self) {
                return subscripted.accessorBlock.map(forwards) ?? false
            }
            if let variable = decl.as(VariableDeclSyntax.self) {
                return variable.bindings.allSatisfy { binding in
                    if let accessors = binding.accessorBlock { return forwards(accessors) }
                    return binding.initializer.map { forwards($0.value) } ?? false
                }
            }
            return false
        }

        static func forwards(_ block: AccessorBlockSyntax) -> Swift.Bool {
            switch block.accessors {
            case .getter(let statements):
                return forwards(statements)

            case .accessors(let accessors):
                return !accessors.isEmpty && accessors.allSatisfy { $0.body.map { forwards($0.statements) } ?? false }
            }
        }

        static func forwards(_ statements: CodeBlockItemListSyntax) -> Swift.Bool {
            guard statements.count == 1, let item = statements.first?.item else { return false }
            if let expression = item.as(ExprSyntax.self) { return forwards(expression) }
            if let returned = item.as(ReturnStmtSyntax.self) { return returned.expression.map(forwards) ?? true }
            if let statement = item.as(ExpressionStmtSyntax.self) { return forwards(statement.expression) }
            return false
        }

        static func forwards(_ expression: ExprSyntax) -> Swift.Bool {
            if let sequence = expression.as(SequenceExprSyntax.self) {
                let elements = Swift.Array(sequence.elements)
                guard elements.count == 3, elements[1].is(AssignmentExprSyntax.self) else { return false }
                return calls(in: elements[0]) == 0 && calls(in: elements[2]) == 0
            }
            return calls(in: expression).map { $0 <= 1 } ?? false
        }

        static func calls(in expression: ExprSyntax) -> Swift.Int? {
            var count = 0
            for node in [Syntax(expression)] + expression.descendants {
                switch node.kind {
                case .functionCallExpr, .macroExpansionExpr:
                    count += 1

                case .closureExpr, .ternaryExpr, .ifExpr, .switchExpr, .binaryOperatorExpr, .asExpr, .isExpr,
                    .expressionSegment, .sequenceExpr, .prefixOperatorExpr, .postfixOperatorExpr:
                    return nil

                default:
                    break
                }
            }
            return count
        }
    }

    extension SyntaxProtocol {
        fileprivate var descendants: [Syntax] {
            children(viewMode: .sourceAccurate).flatMap { [Syntax($0)] + $0.descendants }
        }
    }
#endif
