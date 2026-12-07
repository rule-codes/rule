public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `chained rawvalue access` = Lint.Rule(
        id: "chained rawvalue access",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "chained rawvalue access member chain",
                source: "let normalized = value.rawValue.lowercased()",
                path: "Sources/Raw Value Core/ChainedAccess.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "chained rawvalue access terminal access",
                source: "let raw = value.rawValue",
                path: "Sources/Raw Value Core/TerminalAccess.swift",
                expectation: .clean
            ),
            .init(
                id: "chained rawvalue access raw-valued enum of the package",
                source: "public enum Token: String { case keepAlive = \"keep-alive\" }\n"
                    + "func spelling(_ token: Token) -> String { token.rawValue.lowercased() }",
                path: "Sources/Raw Value Core/Token.swift",
                expectation: .clean
            ),
            .init(
                id: "chained rawvalue access raw type spelled with its module",
                source: "public enum Token: Swift.String { case keepAlive = \"keep-alive\" }\n"
                    + "func spelling(_ token: Token) -> String { token.rawValue.lowercased() }",
                path: "Sources/Raw Value Core/Token.swift",
                expectation: .clean
            ),
            .init(
                id: "chained rawvalue access string boundary",
                source: #"let example = "value.rawValue.lowercased()""#,
                path: "Tests/Raw Value Tests/ChainExample.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            let visitor = RawValueChainVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                index: source.index
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

private let chainedRawvalueAccessMessage: Swift::String =
    "[chained rawvalue access] [CONV-016]: chaining `.rawValue.method()` (or "
    + "paren-wrapped `(x.rawValue).method()`, which is semantically identical) escapes "
    + "the typed system. Prefer `.retag()` (Tier 1) / `.map()` (Tier 2) / `Type.min(a, b)` "
    + "/ a typed accessor exposed by the wrapper, per [INFRA-103]. If the wrapper IS "
    + "what this site implements (typed-system bottom-out), escalate to supervisor and "
    + "apply `// swift-linter:disable:next chained rawvalue access` with a "
    + "`// REASON: <citation>` continuation. An enum of the package with a raw type "
    + "(`enum Token: String`) does not fire when the receiver is a parameter of that type or is "
    + "named for it: its raw value is its spelling, not a wrapper's storage."

internal final class RawValueChainVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let index: Lint.Source.Index
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        index: Lint.Source.Index
    ) {
        self.index = index
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard let base = node.base else { return .visitChildren }
        let unwrapped = Self.peelParens(base)
        guard let baseAccess = unwrapped.as(MemberAccessExprSyntax.self),
            baseAccess.declName.baseName.text == "rawValue"
        else { return .visitChildren }
        if let receiver = baseAccess.base,
            rawValueReceiverIsRawValuedEnum(receiver, at: Syntax(node), index: index)
        {
            return .visitChildren
        }
        let token = node.declName.baseName
        let location = converter.location(for: token.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "chained rawvalue access",
                message: chainedRawvalueAccessMessage
            )
        )
        return .visitChildren
    }

    private static func peelParens(_ expr: ExprSyntax) -> ExprSyntax {
        var current = expr
        while true {
            if let tuple = current.as(TupleExprSyntax.self),
                tuple.elements.count == 1,
                let only = tuple.elements.first?.expression,
                tuple.elements.first?.label == nil
            {
                current = only
                continue
            }
            if let optionalChain = current.as(OptionalChainingExprSyntax.self) {
                current = optionalChain.expression
                continue
            }
            if let forceUnwrap = current.as(ForceUnwrapExprSyntax.self) {
                current = forceUnwrap.expression
                continue
            }
            break
        }
        return current
    }
}
