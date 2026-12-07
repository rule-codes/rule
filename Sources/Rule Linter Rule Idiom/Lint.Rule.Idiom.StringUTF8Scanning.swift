public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `string utf8 scanning` = Lint.Rule(
        id: "string utf8 scanning",
        default: .error,
        suppression: .next,
        controls: [
            .init(
                id: "string utf8 scanning scalar append",
                source: "func build(_ text: inout String, _ scalar: Unicode.Scalar) { text.unicodeScalars.append(scalar) }",
                path: "Sources/Idiom Consumer/Append.swift",
                expectation: .clean
            ),
            .init(
                id: "string utf8 scanning unicode scalars",
                source: "func scan(content: String) { _ = content.unicodeScalars.firstIndex(of: \"x\") }",
                path: "Sources/String Core/UnicodeScalars.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "string utf8 scanning utf8",
                source: "func scan(content: String) { _ = content.utf8.firstIndex(of: 0x78) }",
                path: "Sources/String Core/UTF8.swift",
                expectation: .clean
            ),
            .init(
                id: "string utf8 scanning general category",
                source: "func printable(_ text: String) -> Bool { text.unicodeScalars.allSatisfy { $0.properties.generalCategory != .control } }",
                path: "Sources/String Core/Printable.swift",
                expectation: .clean
            ),
            .init(
                id: "string utf8 scanning code point ranges",
                source: "func encode(_ input: String) -> [Unicode.Scalar] { Array(input.unicodeScalars).filter { $0.value < 0x80 } }\n"
                    + "func controls(_ text: String) -> Bool { for scalar in text.unicodeScalars { "
                    + "if scalar.value <= 0x1F { return true } }; return false }\n"
                    + "func valid(_ text: String, allowing allowed: (Unicode.Scalar) -> Bool) -> Bool { "
                    + "var scalars = text.unicodeScalars.makeIterator(); while let scalar = scalars.next() { "
                    + "guard allowed(scalar) else { return false } }; return true }",
                path: "Sources/String Core/CodePoints.swift",
                expectation: .clean
            ),
            .init(
                id: "string utf8 scanning value beside a byte search",
                source: "func scan(content: String) -> Int { _ = content.unicodeScalars.firstIndex(of: \"x\"); return count.value }",
                path: "Sources/String Core/Count.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "string utf8 scanning Foundation",
                source: "import Foundation\nfunc scan(content: String) { _ = content.unicodeScalars.firstIndex(of: \"x\") }",
                path: "Sources/String Foundation Integration/UnicodeScalars.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !idiomFileImportsFoundation(source.tree) else {
                return []
            }
            let visitor = IdiomStringUTF8ScanningVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

@usableFromInline
internal let idiomStringUTF8ScanningMessage: Swift::String =
    "[string utf8 scanning] [IMPL-089]: `.unicodeScalars` access is "
    + "the wrong code-unit view for Foundation-free string scanning. "
    + "Use `.utf8` — byte-literal matching is O(n), no Unicode table "
    + "dependency, and the correct semantics for newline discovery, "
    + "substring search, percent decoding, path component splitting. "
    + "An algorithm DEFINED over Unicode scalars / code points rather than bytes — e.g. RFC 3492 Punycode, "
    + "or a Unicode normalization / case-mapping algorithm — is not reported: the declaration that reads the "
    + "scalars returns `Unicode.Scalar` values, takes a function of them, or compares a scalar's `value` with a "
    + "number; a `for` loop body or closure predicate over the scalars consults their `properties`. "
    + "The code changes: scan `.utf8`; a code-point algorithm takes or returns `Unicode.Scalar` values."

private let idiomFoundationModuleFamily: Swift::Set<Swift::String> = [
    "Foundation",
    "FoundationEssentials",
    "FoundationNetworking",
    "FoundationXML",
]

internal func idiomFileImportsFoundation(_ tree: SourceFileSyntax) -> Swift::Bool {
    for statement in tree.statements {
        guard let importDecl = statement.item.as(ImportDeclSyntax.self) else { continue }
        let firstComponent =
            importDecl.path.trimmedDescription.split(separator: ".").first.map(Swift::String.init)
            ?? importDecl.path.trimmedDescription
        if idiomFoundationModuleFamily.contains(firstComponent) {
            return true
        }
    }
    return false
}

internal final class IdiomStringUTF8ScanningVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    /// `s.unicodeScalars.append(...)` and the other mutating members write rather than scan, so
    /// they aren't reported.
    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.declName.baseName.text == "unicodeScalars" else { return .visitChildren }
        if let outer = node.parent?.as(MemberAccessExprSyntax.self),
            ["append", "insert", "removeAll", "reserveCapacity"].contains(outer.declName.baseName.text)
        {
            return .visitChildren
        }
        if idiomScalarReadConsultsProperties(node) || idiomDeclarationWorksInCodePoints(Syntax(node)) {
            return .visitChildren
        }
        let location = converter.location(
            for: node.declName.baseName.positionAfterSkippingLeadingTrivia
        )
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "string utf8 scanning",
                message: idiomStringUTF8ScanningMessage
            )
        )
        return .visitChildren
    }
}

/// The loop body of `for scalar in text.unicodeScalars`, or the closures passed to the member called on
/// `text.unicodeScalars` (`allSatisfy`, `filter`, `map`, …), read `properties`: the algorithm is defined
/// over Unicode scalar properties, which a byte view cannot express.
internal func idiomScalarReadConsultsProperties(_ node: MemberAccessExprSyntax) -> Swift::Bool {
    var regions: [Syntax] = []
    if let loop = node.parent?.as(ForStmtSyntax.self), loop.sequence.id == ExprSyntax(node).id {
        regions.append(Syntax(loop.body))
        if let filter = loop.whereClause { regions.append(Syntax(filter)) }
    } else if let member = node.parent?.as(MemberAccessExprSyntax.self),
        let call = member.parent?.as(FunctionCallExprSyntax.self),
        call.calledExpression.id == ExprSyntax(member).id
    {
        for argument in call.arguments where argument.expression.is(ClosureExprSyntax.self) {
            regions.append(Syntax(argument.expression))
        }
        if let trailing = call.trailingClosure { regions.append(Syntax(trailing)) }
        for additional in call.additionalTrailingClosures { regions.append(Syntax(additional.closure)) }
    }
    return regions.contains { region in
        region.tokens(viewMode: .sourceAccurate).contains { token in
            token.tokenKind == .identifier("properties")
                && token.parent?.parent?.is(MemberAccessExprSyntax.self) == true
        }
    }
}

/// The function-like declaration around `node` works in code points: it returns `Unicode.Scalar` values, takes a
/// function of them, or compares a scalar's `value` with a number.
internal func idiomDeclarationWorksInCodePoints(_ node: Syntax) -> Swift::Bool {
    var current: Syntax? = node.parent
    var declaration: Syntax?
    var signature: Syntax?
    while let candidate = current {
        if let function = candidate.as(FunctionDeclSyntax.self) {
            declaration = candidate
            signature = Syntax(function.signature)
            break
        }
        if let initializer = candidate.as(InitializerDeclSyntax.self) {
            declaration = candidate
            signature = Syntax(initializer.signature)
            break
        }
        if let subscriptDecl = candidate.as(SubscriptDeclSyntax.self) {
            declaration = candidate
            signature = Syntax(subscriptDecl.parameterClause)
            break
        }
        if candidate.is(AccessorDeclSyntax.self) || candidate.is(AccessorBlockSyntax.self)
            || candidate.is(DeinitializerDeclSyntax.self)
        {
            declaration = candidate
            break
        }
        current = candidate.parent
    }
    guard let declaration else { return false }
    if let signature, idiomSignatureWorksInCodePoints(signature) { return true }
    return declaration.tokens(viewMode: .sourceAccurate).contains { token in
        guard token.parent?.parent?.is(MemberAccessExprSyntax.self) == true,
            token.tokenKind == .identifier("value")
        else { return false }
        var around: Syntax? = token.parent?.parent?.parent
        while let candidate = around, !candidate.is(CodeBlockItemSyntax.self), !candidate.is(ConditionElementSyntax.self) {
            if let sequence = candidate.as(SequenceExprSyntax.self) {
                return sequence.elements.contains { $0.is(IntegerLiteralExprSyntax.self) }
                    || sequence.tokens(viewMode: .sourceAccurate).contains {
                        if case .integerLiteral = $0.tokenKind { return true }
                        return false
                    }
            }
            if let call = candidate.as(FunctionCallExprSyntax.self) {
                return call.calledExpression.tokens(viewMode: .sourceAccurate).contains {
                    if case .integerLiteral = $0.tokenKind { return true }
                    return false
                }
            }
            around = candidate.parent
        }
        return false
    }
}

/// A signature that returns `Unicode.Scalar` values or takes a function of them: the scalars are the algorithm's
/// unit. A parameter that is one scalar alone is not enough.
internal func idiomSignatureWorksInCodePoints(_ signature: Syntax) -> Swift::Bool {
    func names(_ node: some SyntaxProtocol) -> Swift::Bool { node.trimmedDescription.contains("Unicode.Scalar") }
    if let function = signature.as(FunctionSignatureSyntax.self) {
        if let returned = function.returnClause, names(returned) { return true }
        return function.parameterClause.parameters.contains { parameter in
            names(parameter.type) && parameter.type.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .arrow }
        }
    }
    return false
}
