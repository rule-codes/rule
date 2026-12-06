public import Rule_Model
import SwiftParser
import SwiftSyntax

extension Rule.Counted {
    /// What counting needs of a package's `Package.swift`: its name and its library targets.
    public struct Manifest: Sendable, Hashable {
        /// A library target: the product that ships it, its name, and the directory of its sources.
        public struct Library: Sendable, Hashable {
            public let product: Swift.String
            public let target: Swift.String
            public let path: Swift.String
        }

        public let text: Swift.String

        public init(_ text: Swift.String) {
            self.text = text
        }

        /// The `name:` of `Package(name: …)`: the package's identity in the fleet, whose repository has that name.
        public var name: Swift.String? {
            let package = Self.calls(in: Parser.parse(source: text)).first { $0.calledExpression.trimmedDescription == "Package" }
            return package.flatMap { Self.argument($0, "name") }.flatMap(Self.literal)
        }

        /// The targets of the package's library products, in order, each with the directory of its sources.
        public var libraries: [Library] {
            let calls = Self.calls(in: Parser.parse(source: text))
            var named: [Swift.String] = []
            var products: [Swift.String: Swift.String] = [:]
            for call in calls where Self.member(call) == "library" {
                guard let product = Self.argument(call, "name").flatMap(Self.literal),
                    let targets = Self.argument(call, "targets")?.as(ArrayExprSyntax.self)
                else { continue }
                for element in targets.elements {
                    guard let name = Self.literal(element.expression), !named.contains(name) else { continue }
                    named.append(name)
                    products[name] = product
                }
            }
            return named.map { name in
                let declaration = calls.first { call in
                    Self.member(call) == "target" && Self.argument(call, "name").flatMap(Self.literal) == name
                }
                let path = declaration.flatMap { Self.argument($0, "path") }.flatMap(Self.literal)
                return .init(product: products[name] ?? name, target: name, path: path ?? "Sources/\(name)")
            }
        }

        static func calls(in tree: SourceFileSyntax) -> [FunctionCallExprSyntax] {
            final class Collector: SyntaxVisitor {
                var calls: [FunctionCallExprSyntax] = []
                override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                    calls.append(node)
                    return .visitChildren
                }
            }
            let collector = Collector(viewMode: .sourceAccurate)
            collector.walk(tree)
            return collector.calls
        }

        /// The member a call like `.library(…)` names.
        static func member(_ call: FunctionCallExprSyntax) -> Swift.String? {
            guard let access = call.calledExpression.as(MemberAccessExprSyntax.self), access.base == nil else { return nil }
            return access.declName.baseName.text
        }

        static func argument(_ call: FunctionCallExprSyntax, _ label: Swift.String) -> ExprSyntax? {
            call.arguments.first { $0.label?.text == label }?.expression
        }

        static func literal(_ expression: ExprSyntax) -> Swift.String? {
            guard let literal = expression.as(StringLiteralExprSyntax.self), literal.segments.count == 1,
                let segment = literal.segments.first?.as(StringSegmentSyntax.self)
            else { return nil }
            return segment.content.text
        }
    }
}
