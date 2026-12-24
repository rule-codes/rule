#if Command
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme {
        package struct Manifest: Sendable, Hashable {
            package let products: [Product]
            package let traits: [Swift.String]
            package let enabled: [Swift.String]
            package let platforms: [Swift.String]
            package let supports: [Swift.String]
            package let sources: [Swift.String]

            package init(
                products: [Product] = [],
                traits: [Swift.String] = [],
                enabled: [Swift.String] = [],
                platforms: [Swift.String] = [],
                supports: [Swift.String] = [],
                sources: [Swift.String] = []
            ) {
                self.products = products
                self.traits = traits
                self.enabled = enabled
                self.platforms = platforms
                self.supports = supports
                self.sources = sources
            }
        }
    }

    extension Rule.Readme.Manifest {
        package init(_ text: Swift.String) {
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
            var enabled: [Swift.String] = []
            for element in elements("traits") {
                if let name = Self.literal(element) {
                    traits.append(name)
                } else if let call = element.as(FunctionCallExprSyntax.self), Self.member(call) == "default",
                    let names = Self.argument(call, "enabledTraits")?.as(ArrayExprSyntax.self)
                {
                    enabled += names.elements.compactMap { Self.literal($0.expression) }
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
                let spelled: Swift.String =
                    if let literal = Self.literal(version) {
                        literal
                    } else if let member = version.as(MemberAccessExprSyntax.self)?.declName.baseName.text, member.hasPrefix("v") {
                        Swift.String(member.dropFirst().map { $0 == "_" ? "." : $0 })
                    } else {
                        version.trimmedDescription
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
            self.init(products: products, traits: traits, enabled: enabled, platforms: platforms, supports: supports, sources: sources)
        }

        package func trait(of library: Swift.String) -> Swift.String? {
            let words = library.split(separator: " ")
            let suffixes = Swift.Set(words.indices.dropFirst().map { words[$0...].joined() })
            return traits.filter { !enabled.contains($0) && suffixes.contains(Swift.String($0.filter { $0 != "_" })) }
                .max { $0.count < $1.count }
        }

        package var libraries: [Swift.String] { products.filter { $0.kind == "library" }.map(\.name) }

        package var module: Swift.String? {
            libraries.first.map(Rule.Module.name(of:))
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
#endif
