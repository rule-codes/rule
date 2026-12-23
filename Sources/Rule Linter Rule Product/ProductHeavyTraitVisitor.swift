#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ProductHeavyTraitVisitor {
    }

    extension TokenKind {
        fileprivate var isStringSegment: Swift::Bool {
            if case .stringSegment = self { return true }
            return false
        }
    }

    extension ProductHeavyTraitVisitor {
        static let heavy: Swift::Set<Swift::String> = [
            "asynchttpclient", "nio", "swiftnio", "hummingbird", "grdb", "sqlite", "postgresql", "postgres",
            "postgresnio", "mysql", "redis", "vapor", "composablearchitecture",
        ]

        static func found(
            in tree: some SyntaxProtocol
        ) -> [(position: AbsolutePosition, trait: Swift::String, package: Swift::String)] {
            var found: [(position: AbsolutePosition, trait: Swift::String, package: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(FunctionCallExprSyntax.self),
                    node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "package",
                    let traits = node.arguments.first(where: { $0.label?.text == "traits" })
                else { return .visitChildren }
                let address = node.arguments.first { ["url", "path"].contains($0.label?.text ?? "") }
                let package =
                    address.flatMap { literal($0.expression) }?.split(separator: "/").last
                    .map { Swift::String($0.hasSuffix(".git") ? $0.dropLast(4) : $0[...]) } ?? "a package"
                for literal in traits.expression.tokens(viewMode: .sourceAccurate) where literal.tokenKind.isStringSegment {
                    let name = literal.text
                    let key = Swift::String(name.lowercased().filter { $0.isLetter || $0.isNumber })
                    if heavy.contains(key) {
                        found.append((literal.positionAfterSkippingLeadingTrivia, name, package.lowercased()))
                    }
                }
                return .skipChildren
            }
            return found
        }

        static func literal(_ expression: ExprSyntax) -> Swift::String? {
            guard let literal = expression.as(StringLiteralExprSyntax.self) else { return nil }
            return literal.segments.compactMap { $0.as(StringSegmentSyntax.self)?.content.text }.joined()
        }
    }
#endif
