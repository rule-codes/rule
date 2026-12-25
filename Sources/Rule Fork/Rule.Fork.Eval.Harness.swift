#if Command
    package import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Fork.Eval {
        package enum Harness: Swift.Sendable, Swift.Hashable {
            case benchmark
            case collections
            case plain
        }
    }

    extension Rule.Fork.Eval.Harness {
        package static func found(in manifest: Swift.String) -> (harness: Rule.Fork.Eval.Harness, targets: [Swift.String])? {
            let finder = Finder(viewMode: .sourceAccurate)
            finder.walk(Parser.parse(source: manifest))
            let using = finder.found.filter { $0.products.contains("Benchmark") }
            if !using.isEmpty { return (.benchmark, using.map(\.name)) }
            let collections = finder.packages.contains { $0.hasSuffix("/swift-collections-benchmark") }
            let named = finder.found.filter { $0.name.lowercased().contains("benchmark") || $0.path.hasPrefix("Benchmarks") }
            if named.isEmpty { return nil }
            return (collections ? .collections : .plain, named.map(\.name))
        }

        package static func raised(_ manifest: Swift.String) -> Swift.String {
            guard let found = manifest.firstRange(of: ".macOS("), let end = manifest[found.upperBound...].firstIndex(of: ")") else { return manifest }
            var level = end
            if manifest[found.upperBound..<end].contains("("), let outer = manifest[manifest.index(after: end)...].firstIndex(of: ")") { level = outer }
            return manifest[..<found.upperBound] + "\"\(Self.floor)\"" + manifest[level...]
        }

        static let floor = "15.0"

        package static func tasks(_ listed: Swift.String, of sources: [Swift.String]) -> [Swift.String] {
            var declared: Swift.Set<Swift.String> = []
            for source in sources {
                let words = source.split { !($0.isLetter || $0.isNumber || $0 == "_") }
                for (word, next) in zip(words, words.dropFirst()) where ["struct", "class", "enum", "actor"].contains(word) {
                    declared.insert(Swift.String(next))
                }
            }
            return listed.split(separator: "\n").map(Swift.String.init).filter { task in
                declared.contains(Swift.String(task.prefix { $0.isLetter || $0.isNumber || $0 == "_" }))
            }
        }
    }

    private final class Finder: SyntaxVisitor {
        var found: [(name: Swift.String, path: Swift.String, products: [Swift.String])] = []
        var packages: [Swift.String] = []

        static func text(_ label: Swift.String, of node: FunctionCallExprSyntax) -> Swift.String? {
            node.arguments.first { $0.label?.text == label }?.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            let called = node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            if called == "package", let url = Self.text("url", of: node) {
                packages.append(url.hasSuffix(".git") ? Swift.String(url.dropLast(4)) : url)
            }
            guard called == "executableTarget", let name = Self.text("name", of: node) else { return .visitChildren }
            let products = Products(viewMode: .sourceAccurate)
            products.walk(node)
            found.append((name, Self.text("path", of: node) ?? "", products.found))
            return .visitChildren
        }
    }

    private final class Products: SyntaxVisitor {
        var found: [Swift.String] = []

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "product", let name = Finder.text("name", of: node) {
                found.append(name)
            }
            return .visitChildren
        }
    }
#endif
