internal import Lint
internal import SwiftSyntax

internal func namingCompoundSuiteRepair(_ source: borrowing Lint.Source.Parsed) -> Lint.Rule.Repair.Proposal {
    var renames: [Swift::String: Swift::String] = [:]
    for statement in source.tree.statements {
        guard let decl = statement.item.as(DeclSyntax.self),
            let suite = namingCompoundSuiteDeclaration(decl),
            suite.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Suite" }),
            let renamed = namingCompoundSuiteFallback(suite.name.text)
        else { continue }
        renames[suite.name.text] = renamed
    }
    guard !renames.isEmpty, let files = namingTargetFiles(of: source) else { return .unchanged }
    let taken = renames.values.map { "`\($0)`" }
    for file in files where taken.contains(where: { file.tree.description.contains($0) }) {
        return .unchanged
    }
    var edits: [Lint.Rule.Repair.Edit<Lint.Source.Path, Swift::String>] = []
    for file in files {
        let rewriter = NamingCompoundSuiteRewriter(renames: renames)
        let rewritten = rewriter.visit(file.tree)
        guard rewriter.changed else { continue }
        edits.append(.rewrite(path: Lint.Source.Path(file.path), contents: rewritten.description))
    }
    return edits.isEmpty ? .unchanged : .edits(edits)
}

internal func namingCompoundSuiteFallback(_ name: Swift::String) -> Swift::String? {
    guard !name.hasPrefix("`"), name.hasSuffix("Tests") else { return nil }
    let subject = name.dropLast("Tests".count)
    guard let first = subject.first, first.isUppercase, subject.count > 1,
        subject.dropFirst().allSatisfy({ $0.isLowercase || $0.isNumber })
    else { return nil }
    return Swift::String(subject) + " Tests"
}

private func namingCompoundSuiteDeclaration(_ decl: DeclSyntax) -> (attributes: AttributeListSyntax, name: TokenSyntax)? {
    if let node = decl.as(StructDeclSyntax.self) { return (node.attributes, node.name) }
    if let node = decl.as(ClassDeclSyntax.self) { return (node.attributes, node.name) }
    if let node = decl.as(EnumDeclSyntax.self) { return (node.attributes, node.name) }
    if let node = decl.as(ActorDeclSyntax.self) { return (node.attributes, node.name) }
    return nil
}

private final class NamingCompoundSuiteRewriter: SyntaxRewriter {
    let renames: [Swift::String: Swift::String]
    var changed: Swift::Bool = false

    init(renames: [Swift::String: Swift::String]) {
        self.renames = renames
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ token: TokenSyntax) -> TokenSyntax {
        guard case .identifier(let text) = token.tokenKind, let renamed = renames[text] else { return token }
        if let member = token.parent?.parent?.as(MemberAccessExprSyntax.self), member.declName.baseName.id == token.id {
            return token
        }
        changed = true
        return token.with(\.tokenKind, .identifier("`\(renamed)`"))
    }
}
