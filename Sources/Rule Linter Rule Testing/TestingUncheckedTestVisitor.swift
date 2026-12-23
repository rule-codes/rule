#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct TestingUncheckedTestVisitor {
        let declared: Swift::Set<Swift::String>
        let defaults: Swift::Set<Swift::String>
    }

    extension TestingUncheckedTestVisitor {

        func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            var found: [Lint.Rule.Site] = []
            for call in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                guard call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "withKnownIssue",
                    !Self.linksIssue(call.arguments.trimmedDescription), !testNamesIssue(Syntax(call)), !suitesNameIssue(Syntax(call))
                else { continue }
                found.append(Lint.Rule.Site(call, case: "known issue", severity: .note))
            }
            Lint.Syntax.walk(in: tree) { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    found += self.function(function)
                    return .skipChildren
                }
                if let type = Lint.Scope.Declaration.nominal(node), let finding = suite(type.attributes, name: type.name) { found.append(finding) }
                return .visitChildren
            }
            return found
        }

        private func function(_ node: FunctionDeclSyntax) -> [Lint.Rule.Site] {
            guard Self.isTest(node) else { return [] }
            var found: [Lint.Rule.Site] = []
            let name = Self.plain(node.name)
            if let conditions = unmet(Syntax(node)) {
                found.append(Lint.Rule.Site(node.name, case: "uncompiled", ["name": name, "conditions": conditions]))
            }
            if let attribute = Self.attribute(node.attributes, named: "Test"), Self.disables(attribute),
                !Self.names(attribute), !suitesNameIssue(Syntax(node))
            {
                found.append(
                    Lint.Rule.Site(node.name, case: "disabled test", ["name": name], severity: Self.files(attribute) ? .note : nil)
                )
            }
            return found
        }

        private func suite(_ attributes: AttributeListSyntax, name: TokenSyntax) -> Lint.Rule.Site? {
            guard let attribute = Self.attribute(attributes, named: "Suite"), Self.disables(attribute), !Self.names(attribute),
                !suitesNameIssue(Syntax(attribute))
            else { return nil }
            return Lint.Rule.Site(
                name,
                case: "disabled suite",
                ["name": Self.plain(name)],
                severity: Self.files(attribute) ? .note : nil
            )
        }

        private func unmet(_ node: Syntax) -> Swift::String? {
            var chain: [(clause: IfConfigClauseSyntax, earlier: [ExprSyntax])] = []
            var current = node.parent
            while let candidate = current {
                if let clause = candidate.as(IfConfigClauseSyntax.self), let list = clause.parent?.as(IfConfigClauseListSyntax.self) {
                    var earlier: [ExprSyntax] = []
                    for sibling in list {
                        if sibling.id == clause.id { break }
                        if let condition = sibling.condition { earlier.append(condition) }
                    }
                    chain.append((clause, earlier))
                }
                current = candidate.parent
            }
            guard !chain.isEmpty else { return nil }
            for build in `Testing Checked Build`.all {
                var met: Swift::Bool? = true
                for (clause, earlier) in chain {
                    if let condition = clause.condition {
                        met = `Testing Checked Build`.and(met, build.meets(condition, declared: declared, defaults: defaults))
                    }
                    for condition in earlier {
                        met = `Testing Checked Build`.and(
                            met,
                            build.meets(condition, declared: declared, defaults: defaults).map { !$0 }
                        )
                    }
                }
                if met != false { return nil }
            }
            return chain.reversed().map { clause, earlier in
                let own = clause.condition.map { "`\(clause.poundKeyword.text) \($0.trimmedDescription)`" } ?? "`#else`"
                guard clause.condition == nil || !earlier.isEmpty else { return own }
                return own + " after " + earlier.map { "`\($0.trimmedDescription)`" }.joined(separator: ", ")
            }.joined(separator: " in ")
        }

        private func testNamesIssue(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if let function = candidate.as(FunctionDeclSyntax.self),
                    let attribute = Self.attribute(function.attributes, named: "Test")
                {
                    return Self.names(attribute)
                }
                current = candidate.parent
            }
            return false
        }

        private func suitesNameIssue(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                let attributes = Lint.Scope.Declaration.nominal(candidate)?.attributes
                if let attributes, let suite = Self.attribute(attributes, named: "Suite"), Self.names(suite) { return true }
                current = candidate.parent
            }
            return false
        }

        static func plain(_ name: TokenSyntax) -> Swift::String {
            Swift::String(name.text.trimmingPrefix("`").reversed().drop { $0 == "`" }.reversed())
        }

        static func isTest(_ node: FunctionDeclSyntax) -> Swift::Bool {
            if attribute(node.attributes, named: "Test") != nil { return true }
            guard node.name.text.hasPrefix("test"), node.signature.parameterClause.parameters.isEmpty else { return false }
            var current = node.parent
            while let candidate = current {
                if let type = candidate.as(ClassDeclSyntax.self) {
                    return type.inheritanceClause?.inheritedTypes.contains {
                        $0.type.trimmedDescription.hasSuffix("XCTestCase")
                    } ?? false
                }
                if candidate.is(MemberBlockItemListSyntax.self) || candidate.is(MemberBlockItemSyntax.self)
                    || candidate.is(MemberBlockSyntax.self) || candidate.is(IfConfigClauseSyntax.self)
                    || candidate.is(IfConfigClauseListSyntax.self) || candidate.is(IfConfigDeclSyntax.self)
                {
                    current = candidate.parent
                    continue
                }
                return false
            }
            return false
        }

        static func attribute(_ attributes: AttributeListSyntax, named name: Swift::String) -> AttributeSyntax? {
            for element in attributes {
                guard case .attribute(let attribute) = element else { continue }
                let attributeName = attribute.attributeName.trimmedDescription
                if attributeName == name || attributeName.hasSuffix(".\(name)") { return attribute }
            }
            return nil
        }

        static func disables(_ attribute: AttributeSyntax) -> Swift::Bool {
            traits(of: attribute).contains { name, arguments in
                switch name {
                case "disabled":
                    return !(arguments?.contains { $0.label?.text == "if" } ?? false)

                case "enabled":
                    guard let arguments, arguments.count == 1, let only = arguments.first, only.label?.text == "if" else { return false }
                    return only.expression.as(BooleanLiteralExprSyntax.self)?.literal.tokenKind == .keyword(.false)

                default:
                    return false
                }
            }
        }

        static func names(_ attribute: AttributeSyntax) -> Swift::Bool {
            traits(of: attribute).contains { name, arguments in
                ["bug", "disabled"].contains(name) && arguments.map { linksIssue($0.trimmedDescription) } ?? false
            }
        }

        private static func files(_ attribute: AttributeSyntax) -> Swift::Bool {
            traits(of: attribute).contains { name, _ in name == "bug" }
        }

        static func linksIssue(_ text: Swift::String) -> Swift::Bool {
            text.contains(/https:\/\/[^\s"]+\/issues\/[0-9]+/)
        }

        static func traits(of attribute: AttributeSyntax) -> [(name: Swift::String, arguments: LabeledExprListSyntax?)] {
            guard case .argumentList(let arguments) = attribute.arguments else { return [] }
            return arguments.compactMap { argument in
                guard argument.label == nil else { return nil }
                if let member = argument.expression.as(MemberAccessExprSyntax.self), member.base == nil {
                    return (member.declName.baseName.text, nil)
                }
                if let call = argument.expression.as(FunctionCallExprSyntax.self),
                    let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.base == nil
                {
                    return (member.declName.baseName.text, call.arguments)
                }
                return nil
            }
        }
    }
#endif
