public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `declarative manifest` = Lint.Rule(
        id: "declarative manifest",
        default: .warning,
        controls: [
            .init(
                id: "declarative manifest literal",
                source: "let package = Package(name: \"Fixture\", products: [.library(name: \"A\", targets: [\"A\"])])\n\n"
                    + manifestCanonicalSettingsTail,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "declarative manifest mapped products",
                source: "let package = Package(name: \"Fixture\")\n"
                    + "package.products += [\"A\"].map { .library(name: $0, targets: [$0]) }\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "declarative manifest dependency accessor",
                source: "extension Target.Dependency {\n    static var owner: Self { .product(name: \"Owner\", package: \"swift-owner\") }\n}\n\n"
                    + "let package = Package(name: \"Fixture\", targets: [.target(name: \"A\", dependencies: [.owner])])\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "declarative manifest name constant",
                source: "extension String {\n    static let owner: Self = \"Owner\"\n}\n\n"
                    + "let package = Package(name: \"Fixture\", targets: [.target(name: .owner)])\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "declarative manifest literal names",
                source: "let package = Package(name: \"Fixture\", targets: [.target(name: \"A\", dependencies: "
                    + "[.product(name: \"Owner\", package: \"swift-owner\"), .target(name: \"B\")]), .target(name: \"B\")])\n",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "declarative manifest loop",
                source: "let package = Package(name: \"Fixture\")\nfor target in extra {\n    target.swiftSettings = []\n}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = ManifestDeclarativeVisitor(source: source.file, severity: severity, converter: source.converter)
            visitor.scan(source.tree.statements)
            return Lint.Rule.Observation(findings: visitor.matches, coverage: .measured)
        }
    )
}

internal final class ManifestDeclarativeVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    private(set) var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
    }
}

private func manifestDeclarativeIsSettingsTail(_ loop: ForStmtSyntax) -> Swift::Bool {
    guard let sequence = loop.sequence.as(MemberAccessExprSyntax.self),
        let base = sequence.base?.as(DeclReferenceExprSyntax.self)
    else { return false }
    return base.baseName.text == "package" && sequence.declName.baseName.text == "targets"
}

private func manifestDeclarativeIsPackageAppend(_ expression: ExprSyntax) -> Swift::Bool {
    if let call = expression.as(FunctionCallExprSyntax.self),
        let member = call.calledExpression.as(MemberAccessExprSyntax.self),
        member.declName.baseName.text == "append"
    {
        return manifestDeclarativeIsPackageProperty(member.base)
    }
    if let infix = expression.as(InfixOperatorExprSyntax.self),
        let operation = infix.operator.as(BinaryOperatorExprSyntax.self),
        operation.operator.text == "+="
    {
        return manifestDeclarativeIsPackageProperty(infix.leftOperand)
    }
    if let sequence = expression.as(SequenceExprSyntax.self), sequence.elements.count == 3 {
        let elements = Swift::Array(sequence.elements)
        guard let operation = elements[1].as(BinaryOperatorExprSyntax.self), operation.operator.text == "+="
        else { return false }
        return manifestDeclarativeIsPackageProperty(elements[0])
    }
    return false
}

private func manifestDeclarativeIsPackageProperty(_ expression: ExprSyntax?) -> Swift::Bool {
    guard let member = expression?.as(MemberAccessExprSyntax.self),
        let base = member.base?.as(DeclReferenceExprSyntax.self)
    else { return false }
    return base.baseName.text == "package"
}

private func manifestDeclarativeKind(_ item: CodeBlockItemSyntax.Item) -> Swift::String {
    if item.is(ForStmtSyntax.self) || item.is(WhileStmtSyntax.self) || item.is(RepeatStmtSyntax.self) {
        return "a loop other than the settings tail"
    }
    if item.is(FunctionDeclSyntax.self) { return "a function" }
    if let extensionDecl = item.as(ExtensionDeclSyntax.self) {
        switch extensionDecl.extendedType.trimmedDescription {
        case "Target.Dependency", "PackageDescription.Target.Dependency":
            return "an `extension Target.Dependency` whose members stand in for dependencies (write each one out as "
                + "`.product(name: \"…\", package: \"…\")` or `.target(name: \"…\")`)"

        case "String", "Swift.String":
            return "an `extension String` whose constants stand in for names (write each name as a string literal)"

        default:
            return "an extension"
        }
    }
    if item.is(DeclSyntax.self) { return "a declaration other than `let`" }
    return "top-level control flow or a computed statement"
}

extension ManifestDeclarativeVisitor {

    func scan(_ statements: CodeBlockItemListSyntax) {
        for statement in statements {
            let item = statement.item
            if item.is(ImportDeclSyntax.self) { continue }
            if let declaration = item.as(VariableDeclSyntax.self) {
                guard declaration.bindingSpecifier.tokenKind == .keyword(.let) else {
                    record(Syntax(declaration), "a `var`")
                    continue
                }
                recordClosures(in: declaration)
                continue
            }
            if let conditional = item.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements { scan(nested) }
                }
                continue
            }
            if let loop = item.as(ForStmtSyntax.self), manifestDeclarativeIsSettingsTail(loop) { continue }
            if let expression = item.as(ExprSyntax.self), manifestDeclarativeIsPackageAppend(expression) {
                recordClosures(in: expression)
                continue
            }
            record(Syntax(item), manifestDeclarativeKind(item))
        }
    }

    private func recordClosures(in node: some SyntaxProtocol) {
        Lint.Syntax.walk(in: node) { node in
            guard node.is(ClosureExprSyntax.self) else { return .visitChildren }
            record(node, "a closure")
            return .skipChildren
        }
    }

    private func record(_ node: Syntax, _ construct: Swift::String) {
        let location = converter.location(for: node.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "declarative manifest",
                message: "[declarative manifest]: \(construct) makes Package.swift a program, which neither SwiftPM's "
                    + "declarative manifest parser nor rule.codes' manifest rules can read. Write the package out: "
                    + "literal Package(...) arguments, `let` constants, package.<property>.append(...) or += at top "
                    + "level, and #if; one .library per product instead of a map over names. The canonical settings "
                    + "tail is the one sanctioned loop."
            )
        )
    }
}
