internal import Lint
internal import SwiftSyntax

internal final class TestingUncheckedTestVisitor: SyntaxVisitor {
    let declared: Swift::Set<Swift::String>
    let defaults: Swift::Set<Swift::String>
    var found: [(position: AbsolutePosition, message: Swift::String)] = []

    init(declared: Swift::Set<Swift::String>, defaults: Swift::Set<Swift::String>) {
        self.declared = declared
        self.defaults = defaults
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard Self.isTest(node) else { return .skipChildren }
        let name = Self.plain(node.name)
        if let conditions = unmet(Syntax(node)) {
            found.append(
                (
                    node.name.positionAfterSkippingLeadingTrivia,
                    "[unchecked test]: no checked build compiles the test `\(name)`: it is under "
                        + conditions + ", which none of the checked builds meets (Linux, macOS and Windows with "
                        + "every trait on, and Linux with the default traits only). Move the test out of the "
                        + "condition, or make the condition one that a checked build meets."
                )
            )
        }
        if let attribute = Self.attribute(node.attributes, named: "Test"), Self.disables(attribute),
            !Self.names(attribute), !suitesNameIssue(Syntax(node))
        {
            found.append(
                (
                    node.name.positionAfterSkippingLeadingTrivia,
                    "[unchecked test]: the test `\(name)` is disabled without the issue that ends it. Name the "
                        + "issue with `.bug(\"https://github.com/<owner>/<name>/issues/<number>\")` beside the "
                        + "condition that disables it, or remove the test."
                )
            )
        }
        return .skipChildren
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        suite(node.attributes, name: node.name)
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        suite(node.attributes, name: node.name)
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        suite(node.attributes, name: node.name)
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        suite(node.attributes, name: node.name)
    }

    private func suite(_ attributes: AttributeListSyntax, name: TokenSyntax) -> SyntaxVisitorContinueKind {
        guard let attribute = Self.attribute(attributes, named: "Suite"), Self.disables(attribute), !Self.names(attribute),
            !suitesNameIssue(Syntax(attribute))
        else { return .visitChildren }
        found.append(
            (
                name.positionAfterSkippingLeadingTrivia,
                "[unchecked test]: the suite `\(Self.plain(name))` is disabled without the issue that ends it, and none of "
                    + "its tests runs. Name the issue with `.bug(\"https://github.com/<owner>/<name>/issues/<number>\")` "
                    + "beside the condition that disables it, or remove the suite."
            )
        )
        return .visitChildren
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

    private func suitesNameIssue(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            let attributes =
                candidate.as(StructDeclSyntax.self)?.attributes ?? candidate.as(ClassDeclSyntax.self)?.attributes
                ?? candidate.as(EnumDeclSyntax.self)?.attributes ?? candidate.as(ActorDeclSyntax.self)?.attributes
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
        traits(of: attribute).contains { name, _ in name == "bug" }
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
