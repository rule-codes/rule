#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme.Contract {
        final class Visitor: SyntaxVisitor {
            static let methods: Swift.Set<Swift.String> = ["get", "post", "put", "patch", "delete", "head", "options", "trace", "connect"]

            static let unaddressed = [
                "HTTP.Body.", "HTTP.Content", "HTTP.Cookie.", "HTTP.Header.", "HTTP.Query.", "HTTP.Segment.End", "HTTP.Segments.Except",
                "HTTP.Segments.Remaining",
            ]

            var declared: [Declared] = []
            var routes: [Swift.String: Route] = [:]
            var scope: [Swift.String] = []

            init() {
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
                scope.append(Self.spelled(node.extendedType.trimmedDescription))
                return .visitChildren
            }

            override func visitPost(_ node: ExtensionDeclSyntax) { scope.removeLast() }

            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
                scope.append(Self.spelled(node.name.text))
                return .visitChildren
            }

            override func visitPost(_ node: EnumDeclSyntax) { scope.removeLast() }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
                scope.append(Self.spelled(node.name.text))
                let marked = node.attributes.contains { element in
                    element.as(AttributeSyntax.self).map { Self.spelled($0.attributeName.trimmedDescription) == "Interface" } ?? false
                }
                if marked {
                    let functions = node.memberBlock.members
                        .compactMap { $0.decl.as(ProtocolDeclSyntax.self) }
                        .filter { $0.name.text == "Interface" }
                        .flatMap(\.memberBlock.members)
                        .compactMap { $0.decl.as(FunctionDeclSyntax.self) }
                    let requirements = Self.requirements(functions)
                    declared.append(Declared(name: scope.joined(separator: "."), requirements: requirements))
                }
                return .visitChildren
            }

            override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                guard node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }),
                    let binding = node.bindings.first,
                    binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "route"
                else { return .skipChildren }
                let items: CodeBlockItemListSyntax?
                switch binding.accessorBlock?.accessors {
                case .getter(let list):
                    items = list

                case .accessors(let list):
                    items = list.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }?.body?.statements

                case nil:
                    items = nil
                }
                routes[scope.joined(separator: ".")] = items.map(Self.route) ?? Route(method: nil, parts: [], isUnread: true)
                return .skipChildren
            }

            static func requirements(_ functions: [FunctionDeclSyntax]) -> [Requirement] {
                let overloads = Swift.Dictionary(grouping: functions, by: { spelled($0.name.text) })
                return functions.map { function in
                    let parameters = function.signature.parameterClause.parameters
                    let name = spelled(function.name.text)
                    let labels = parameters.map { "\($0.firstName.text):" }.joined()
                    let variant = variant(of: function, among: overloads[name] ?? [])
                    let stem = name == "callAsFunction" ? (variant.isEmpty ? "Run" : "") : capitalized(name)
                    return Requirement(
                        name: "\(name)(\(labels))",
                        symbol: stem + variant,
                        parameters: parameters.map { spelled(($0.secondName ?? $0.firstName).text) }
                    )
                }
            }

            static func variant(of function: FunctionDeclSyntax, among overloads: [FunctionDeclSyntax]) -> Swift.String {
                let labels = labels(of: function)
                guard overloads.count > 1, !labels.isEmpty else { return "" }
                let told = labels.indices.first { last in
                    overloads.count { Self.labels(of: $0).prefix(last + 1) == labels.prefix(last + 1) } == 1
                }
                return labels.prefix((told ?? labels.endIndex - 1) + 1).map(capitalized).joined()
            }

            static func labels(of function: FunctionDeclSyntax) -> [Swift.String] {
                function.signature.parameterClause.parameters.map { parameter in
                    spelled((parameter.firstName.tokenKind == .wildcard ? parameter.secondName ?? parameter.firstName : parameter.firstName).text)
                }
            }

            static func capitalized(_ name: Swift.String) -> Swift.String {
                name.prefix(1).uppercased() + name.dropFirst()
            }

            static func route(_ items: CodeBlockItemListSyntax) -> Route {
                var route = Route(method: nil, parts: [])
                for item in items {
                    if item.item.is(DeclSyntax.self) { continue }
                    guard let expression = item.item.as(ExprSyntax.self) else {
                        route.isUnread = true
                        continue
                    }
                    if let method = method(expression) {
                        route.method = method
                    } else if let parts = parts(expression) {
                        route.parts += parts
                    } else {
                        route.isUnread = true
                    }
                }
                return route
            }

            static func method(_ expression: ExprSyntax) -> Swift.String? {
                guard let access = expression.as(MemberAccessExprSyntax.self) else { return nil }
                let name = access.declName.baseName.text
                let base = access.base.map { unqualified($0.trimmedDescription) }
                guard methods.contains(name), base == nil || base == "HTTP.Method" else { return nil }
                return name.uppercased()
            }

            static func parts(_ expression: ExprSyntax) -> [Route.Part]? {
                if let text = Rule.Readme.Manifest.literal(expression) { return segments(text) }
                if let path = expression.as(KeyPathExprSyntax.self) {
                    guard let property = path.components.last?.component.as(KeyPathPropertyComponentSyntax.self) else { return nil }
                    return [.value(spelled(property.declName.baseName.text), ending: "")]
                }
                guard let call = expression.as(FunctionCallExprSyntax.self) else { return nil }
                let callee = unqualified(call.calledExpression.trimmedDescription)
                let first = call.arguments.first.flatMap { Rule.Readme.Manifest.literal($0.expression) }
                switch callee {
                case "HTTP.Segment":
                    return first.map { [.literal($0)] }

                case "HTTP.Segments":
                    if let first { return segments(first) }
                    guard let array = call.arguments.first?.expression.as(ArrayExprSyntax.self) else { return nil }
                    let texts = array.elements.compactMap { Rule.Readme.Manifest.literal($0.expression) }
                    return texts.count == array.elements.count ? texts.map { .literal($0) } : nil

                case "HTTP.Segment.Value", "HTTP.Segment.form", "HTTP.Segments.Value", "HTTP.Segments.Reserved", "HTTP.Segments.Address",
                    "HTTP.Segments.Path", "HTTP.Target.Rest":
                    guard let ending = call.arguments.first(where: { $0.label?.text == "ending" }) else { return [.value(nil, ending: "")] }
                    return Rule.Readme.Manifest.literal(ending.expression).map { [.value(nil, ending: $0)] }

                case "HTTP.Target.Value":
                    return [.target]

                case "HTTP.Target.Origin":
                    return first.map { [.base(Swift.String($0[...].trimmingSuffix { $0 == "/" }))] }

                case "HTTP.Target.Prefix", "HTTP.Target.Host":
                    return first.map { [.base("//" + $0)] }

                case "HTTP.Query.Pair":
                    let texts = call.arguments.compactMap { Rule.Readme.Manifest.literal($0.expression) }
                    return texts.count == 2 && call.arguments.count == 2 ? [.query(texts[0], texts[1])] : nil

                default:
                    return unaddressed.contains(where: callee.hasPrefix) ? [] : nil
                }
            }

            static func segments(_ text: Swift.String) -> [Route.Part] {
                text.isEmpty ? [.literal("")] : text.split(separator: "/").map { .literal(Swift.String($0)) }
            }

            static func unqualified(_ text: Swift.String) -> Swift.String {
                unspecialized(text).replacing("HTTP::", with: "")
            }

            static func unspecialized(_ text: Swift.String) -> Swift.String {
                var result = ""
                var depth = 0
                for character in text {
                    if character == "<" {
                        depth += 1
                    } else if character == ">" {
                        depth -= 1
                    } else if depth == 0, character != " " {
                        result.append(character)
                    }
                }
                return result
            }

            static func spelled(_ text: Swift.String) -> Swift.String {
                text.filter { $0 != "`" }
            }
        }
    }
#endif
