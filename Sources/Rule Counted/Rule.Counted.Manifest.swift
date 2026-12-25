#if Command
    internal import Tagged
    package import Git
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Counted {
        package struct Manifest: Sendable, Hashable {
            package let text: Swift.String

            package init(_ text: Swift.String) {
                self.text = text
            }
        }
    }

    extension Rule.Counted.Manifest {
        package var name: Swift.String? {
            let package = Self.calls(in: Parser.parse(source: text)).first { $0.calledExpression.trimmedDescription == "Package" }
            return package.flatMap { Self.argument($0, "name") }.flatMap(Self.literal)
        }

        package var traits: [Swift.String] {
            let package = Self.calls(in: Parser.parse(source: text)).first { $0.calledExpression.trimmedDescription == "Package" }
            guard let list = package.flatMap({ Self.argument($0, "traits") })?.as(ArrayExprSyntax.self) else { return [] }
            var names: [Swift.String] = []
            for element in list.elements {
                let name: Swift.String? =
                    if let call = element.expression.as(FunctionCallExprSyntax.self), Self.member(call) == "trait" {
                        Self.argument(call, "name").flatMap(Self.literal)
                    } else {
                        Self.literal(element.expression)
                    }
                if let name, name != "default", !names.contains(name) { names.append(name) }
            }
            return names
        }

        package var locations: [Swift.String: Swift.String] {
            var locations: [Swift.String: Swift.String] = [:]
            for call in Self.calls(in: Parser.parse(source: text)) where Self.member(call) == "package" {
                guard let url = Self.argument(call, "url").flatMap(Self.literal) else { continue }
                locations[Rule.Counted.Scratch.identity(of: url)] = url
            }
            return locations
        }

        package var support: [Swift.String] {
            var products: [Swift.String] = []
            for call in Self.calls(in: Parser.parse(source: text)) where Self.member(call) == "library" {
                guard let product = Self.argument(call, "name").flatMap(Self.literal),
                    let targets = Self.argument(call, "targets")?.as(ArrayExprSyntax.self),
                    targets.elements.contains(where: { Self.literal($0.expression)?.hasSuffix("Test Support") ?? false }),
                    !products.contains(product)
                else { continue }
                products.append(product)
            }
            return products
        }

        package var supporting: [(target: Swift.String, path: Git.Path)] {
            let calls = Self.calls(in: Parser.parse(source: text))
            let targets = calls.filter { Self.member($0) == "library" }.flatMap { call in
                Self.argument(call, "targets")?.as(ArrayExprSyntax.self)?.elements.compactMap { Self.literal($0.expression) } ?? []
            }
            let declarations = Dictionary(
                calls.compactMap { call in
                    Self.member(call) == "target" ? Self.argument(call, "name").flatMap(Self.literal).map { ($0, call) } : nil
                },
                uniquingKeysWith: { first, _ in first }
            )
            var seen: Swift.Set<Swift.String> = []
            return targets.filter { $0.hasSuffix("Test Support") && seen.insert($0).inserted }.compactMap { name in
                let path = declarations[name].flatMap { Self.argument($0, "path") }.flatMap(Self.literal)
                return Git.Path(rawValue: Self.trimmed(path ?? "Sources/\(name)")).map { (name, $0) }
            }
        }

        package var libraries: [Rule.Counted.Manifest.Library] {
            let tree = Parser.parse(source: text)
            let calls = Self.calls(in: tree)
            let shared = tree.statements.flatMap { statement -> [Swift.String] in
                guard let loop = statement.item.as(ForStmtSyntax.self), loop.sequence.trimmedDescription == "package.targets"
                else { return [] }
                return Self.settings(in: Syntax(loop.body))
            }
            var named: [Swift.String] = []
            var products: [Swift.String: Swift.String] = [:]
            let declared = calls.filter { Self.member($0) == "library" }
            for call in declared.filter({ !Self.isDynamic($0) }) + declared.filter(Self.isDynamic) {
                guard let product = Self.argument(call, "name").flatMap(Self.literal),
                    let targets = Self.argument(call, "targets")?.as(ArrayExprSyntax.self)
                else { continue }
                for element in targets.elements {
                    guard let name = Self.literal(element.expression), !named.contains(name), !name.hasSuffix("Test Support")
                    else { continue }
                    named.append(name)
                    products[name] = product
                }
            }
            let declarations = Dictionary(
                calls.compactMap { call in
                    Self.member(call) == "target" ? Self.argument(call, "name").flatMap(Self.literal).map { ($0, call) } : nil
                },
                uniquingKeysWith: { first, _ in first }
            )
            return named.compactMap { name in
                let declaration = declarations[name]
                let path = declaration.flatMap { Self.argument($0, "path") }.flatMap(Self.literal)
                let own = declaration.flatMap { Self.argument($0, "swiftSettings") }.map { Self.settings(in: Syntax($0)) } ?? []
                var settings: [Swift.String] = []
                for setting in shared + own where !settings.contains(setting) { settings.append(setting) }
                let location = Git.Path(rawValue: Self.trimmed(path ?? "Sources/\(name)"))
                guard let location else { return nil }
                return .init(product: .init(_unchecked: products[name] ?? name), target: name, path: location, settings: settings)
            }
        }

        static func isDynamic(_ library: FunctionCallExprSyntax) -> Swift.Bool {
            argument(library, "type")?.trimmedDescription == ".dynamic"
        }

        static func trimmed(_ text: Swift.String) -> Swift.String {
            var text = Swift.Substring(text)
            while text.hasPrefix("./") { text = text.dropFirst(2) }
            while text.hasSuffix("/") { text = text.dropLast() }
            return Swift.String(text)
        }

        static func settings(in node: Syntax) -> [Swift.String] {
            final class Collector: SyntaxVisitor {
                var settings: [Swift.String] = []
                override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                    guard let name = Rule.Counted.Manifest.member(node), Rule.Counted.Manifest.kept.contains(name),
                        node.arguments.allSatisfy({ Rule.Counted.Manifest.isConstant($0.expression) }),
                        !Rule.Counted.Manifest.left.contains(node.arguments.first?.expression.trimmedDescription ?? "")
                    else { return .visitChildren }
                    let setting = Rule.Counted.Manifest.untraited(node)
                    if !settings.contains(setting) { settings.append(setting) }
                    return .skipChildren
                }
            }
            let collector = Collector(viewMode: .sourceAccurate)
            collector.walk(node)
            return collector.settings
        }

        static func untraited(_ setting: FunctionCallExprSyntax) -> Swift.String {
            let conditioned = setting.arguments.contains { argument in
                argument.expression.as(FunctionCallExprSyntax.self).map { member($0) == "when" } ?? false
            }
            guard conditioned else { return setting.trimmedDescription }
            let arguments = setting.arguments.compactMap { argument -> Swift.String? in
                let label = argument.label.map { "\($0.text): " } ?? ""
                guard let condition = argument.expression.as(FunctionCallExprSyntax.self), member(condition) == "when" else {
                    return label + argument.expression.trimmedDescription
                }
                let kept = condition.arguments.filter { $0.label?.text != "traits" }
                guard !kept.isEmpty else { return nil }
                let parts = kept.map { ($0.label.map { "\($0.text): " } ?? "") + $0.expression.trimmedDescription }
                return label + ".when(\(parts.joined(separator: ", ")))"
            }
            return "\(setting.calledExpression.trimmedDescription)(\(arguments.joined(separator: ", ")))"
        }

        static let kept: Swift.Set<Swift.String> = [
            "enableUpcomingFeature", "enableExperimentalFeature", "strictMemorySafety", "define", "defaultIsolation",
            "interoperabilityMode", "swiftLanguageMode",
        ]

        static let left: Swift.Set<Swift.String> = ["\"MemberImportVisibility\""]

        static func isConstant(_ expression: ExprSyntax) -> Swift.Bool {
            if expression.is(StringLiteralExprSyntax.self) || expression.is(BooleanLiteralExprSyntax.self) { return true }
            if let access = expression.as(MemberAccessExprSyntax.self) {
                return access.base.map { $0.is(DeclReferenceExprSyntax.self) || isConstant($0) } ?? true
            }
            if let array = expression.as(ArrayExprSyntax.self) { return array.elements.allSatisfy { isConstant($0.expression) } }
            if let call = expression.as(FunctionCallExprSyntax.self) {
                return call.calledExpression.is(MemberAccessExprSyntax.self) && call.arguments.allSatisfy { isConstant($0.expression) }
            }
            return false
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
#endif
