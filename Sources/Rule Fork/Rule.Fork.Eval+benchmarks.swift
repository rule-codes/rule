#if Command
    import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Fork.Eval {
        package static func benchmarks(in manifest: Swift.String) -> [Swift.String] {
            executables(in: manifest) { name, path in name.lowercased().contains("benchmark") || path.hasPrefix("Benchmarks") }
        }

        package static func executables(
            in manifest: Swift.String,
            where admitted: (_ name: Swift.String, _ path: Swift.String) -> Swift.Bool = { _, _ in true }
        ) -> [Swift.String] {
            let finder = Finder(viewMode: .sourceAccurate)
            finder.walk(Parser.parse(source: manifest))
            return finder.found.filter { admitted($0.name, $0.path) }.map(\.name)
        }
    }

    private final class Finder: SyntaxVisitor {
        var found: [(name: Swift.String, path: Swift.String)] = []

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "executableTarget" else {
                return .visitChildren
            }
            func text(_ label: Swift.String) -> Swift.String? {
                node.arguments.first { $0.label?.text == label }?.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
            }
            if let name = text("name") { found.append((name, text("path") ?? "")) }
            return .visitChildren
        }
    }
#endif
