#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme.Contract {
        final class Visitor: SyntaxVisitor {
            static let methods: Swift.Set<Swift.String> = ["get", "post", "put", "patch", "delete", "head", "options", "trace", "connect"]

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
                    let requirements = node.memberBlock.members
                        .compactMap { $0.decl.as(ProtocolDeclSyntax.self) }
                        .filter { $0.name.text == "Interface" }
                        .flatMap(\.memberBlock.members)
                        .compactMap { $0.decl.as(FunctionDeclSyntax.self) }
                        .map(Self.requirement)
                    declared.append(Declared(name: scope.joined(separator: "."), requirements: requirements))
                }
                return .visitChildren
            }

            override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                guard node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }),
                    let binding = node.bindings.first,
                    binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "route",
                    let accessors = binding.accessorBlock?.accessors
                else { return .skipChildren }
                let items: CodeBlockItemListSyntax?
                switch accessors {
                case .getter(let list):
                    items = list

                case .accessors(let list):
                    items = list.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }?.body?.statements
                }
                guard let items else { return .skipChildren }
                routes[scope.joined(separator: ".")] = Self.route(items)
                return .skipChildren
            }

            static func requirement(_ function: FunctionDeclSyntax) -> Requirement {
                let parameters = function.signature.parameterClause.parameters
                let labels = parameters.map { "\($0.firstName.text):" }.joined()
                let name = spelled(function.name.text)
                return Requirement(
                    name: "\(name)(\(labels))",
                    symbol: name.prefix(1).uppercased() + name.dropFirst(),
                    parameters: parameters.map { spelled(($0.secondName ?? $0.firstName).text) }
                )
            }

            static func route(_ items: CodeBlockItemListSyntax) -> Route {
                var route = Route(method: nil, parts: [])
                for item in items {
                    guard let expression = item.item.as(ExprSyntax.self) else { continue }
                    if let access = expression.as(MemberAccessExprSyntax.self) {
                        let name = access.declName.baseName.text
                        let base = access.base?.trimmedDescription
                        if methods.contains(name), base == nil || base == "HTTP.Method" {
                            route.method = name.uppercased()
                            continue
                        }
                    }
                    guard let call = expression.as(FunctionCallExprSyntax.self) else { continue }
                    let callee = unspecialized(call.calledExpression.trimmedDescription)
                    switch callee {
                    case "HTTP.Segment":
                        if let first = call.arguments.first, let text = Rule.Readme.Manifest.literal(first.expression) {
                            route.parts.append(.literal(text))
                        }

                    case "HTTP.Segment.Value":
                        route.parts.append(.value)

                    case "HTTP.Target.Value":
                        route.parts.append(.target)

                    default:
                        route.parts.append(.other)
                    }
                }
                return route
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
