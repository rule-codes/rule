public import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Readme {
    public struct Manifest: Sendable, Hashable {
        public let products: [Product]
        public let traits: [Swift.String]
        public let platforms: [Swift.String]
        public let supports: [Swift.String]
        public let sources: [Swift.String]

        public init(
            products: [Product] = [],
            traits: [Swift.String] = [],
            platforms: [Swift.String] = [],
            supports: [Swift.String] = [],
            sources: [Swift.String] = []
        ) {
            self.products = products
            self.traits = traits
            self.platforms = platforms
            self.supports = supports
            self.sources = sources
        }
    }
}

extension Rule.Readme.Manifest {
    public init(_ text: Swift.String) {
        let visitor = Visitor()
        visitor.walk(Parser.parse(source: text))
        guard let package = visitor.package else {
            self.init()
            return
        }
        func elements(_ label: Swift.String) -> [ExprSyntax] {
            let argument = package.arguments.first { $0.label?.text == label }
            return argument?.expression.as(ArrayExprSyntax.self)?.elements.map(\.expression) ?? []
        }
        var products: [Rule.Readme.Product] = []
        for element in elements("products") {
            guard let call = element.as(FunctionCallExprSyntax.self), let kind = Self.member(call),
                let name = Self.argument(call, "name").flatMap(Self.literal)
            else { continue }
            products.append(.init(name: name, kind: kind))
        }
        var traits: [Swift.String] = []
        for element in elements("traits") {
            if let name = Self.literal(element) {
                traits.append(name)
            } else if let call = element.as(FunctionCallExprSyntax.self), Self.member(call) == "trait",
                let name = Self.argument(call, "name").flatMap(Self.literal)
            {
                traits.append(name)
            }
        }
        var platforms: [Swift.String] = []
        for element in elements("platforms") {
            guard let call = element.as(FunctionCallExprSyntax.self), let platform = Self.member(call),
                let version = call.arguments.first?.expression
            else { continue }
            let spelled: Swift.String
            if let literal = Self.literal(version) {
                spelled = literal
            } else if let member = version.as(MemberAccessExprSyntax.self)?.declName.baseName.text, member.hasPrefix("v") {
                spelled = Swift.String(member.dropFirst().map { $0 == "_" ? "." : $0 })
            } else {
                spelled = version.trimmedDescription
            }
            platforms.append("\(platform) \(spelled)")
        }
        var supports: [Swift.String] = []
        var sources: [Swift.String] = []
        for element in elements("targets") {
            guard let call = element.as(FunctionCallExprSyntax.self), let kind = Self.member(call),
                kind == "target" || kind == "executableTarget",
                let name = Self.argument(call, "name").flatMap(Self.literal)
            else { continue }
            let path = Self.argument(call, "path").flatMap(Self.literal) ?? "Sources/\(name)"
            sources.append(path)
            if kind == "target", name.hasSuffix("Test Support") { supports.append(path) }
        }
        self.init(products: products, traits: traits, platforms: platforms, supports: supports, sources: sources)
    }

    static func member(_ call: FunctionCallExprSyntax) -> Swift.String? {
        call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
    }

    static func argument(_ call: FunctionCallExprSyntax, _ label: Swift.String) -> ExprSyntax? {
        call.arguments.first { $0.label?.text == label }?.expression
    }

    static func literal(_ expression: ExprSyntax) -> Swift.String? {
        guard let literal = expression.as(StringLiteralExprSyntax.self) else { return nil }
        var text = ""
        for segment in literal.segments {
            guard let piece = segment.as(StringSegmentSyntax.self) else { return nil }
            text += piece.content.text
        }
        return text
    }
}
