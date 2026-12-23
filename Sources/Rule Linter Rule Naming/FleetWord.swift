#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `fleet word` = fleetWordRule(standards: false)

        public static let `fleet word of a standards package` = fleetWordRule(standards: true)
    }

    private func fleetWordRule(standards: Swift::Bool) -> Lint.Rule {
        Lint.Rule(.`fleet word`(standards: standards)) { source in
            guard !Lint.Scope.Target.isTest(source.path) else { return nil }
            let scan = FleetWord.scan(source.tree, standards: standards)
            return scan.found.map { found in
                Lint.Rule.Site(
                    found.node,
                    case: "replaced word",
                    ["meaning": "\(found.word.meaning)", "word": "\(found.word.word)", "name": found.name]
                )
            }
                + scan.unsourced.map { node in
                    Lint.Rule.Site(node, case: "empty source")
                }
        }
    }

    private enum FleetWord {
    }

    extension FleetWord {
        typealias Found = (node: Syntax, name: Swift::String, word: Lint.Word)

        private static let members = index(\.members)
        private static let labels = index(\.labels)
        private static let cases = index(\.cases)
        private static let types = index(\.types)

        private static func index(_ names: KeyPath<Lint.Word, [Swift::String]>) -> [Swift::String: Lint.Word] {
            var index: [Swift::String: Lint.Word] = [:]
            for word in Lint.Word.fleet {
                for name in word[keyPath: names] { index[name] = word }
            }
            return index
        }

        private static let builderMethods: Swift::Set<Swift::String> = [
            "buildBlock", "buildPartialBlock", "buildExpression", "buildOptional", "buildEither", "buildArray",
            "buildLimitedAvailability", "buildFinalResult",
        ]

        private static func isType(_ node: Syntax) -> Swift::Bool {
            node.asProtocol((any DeclGroupSyntax).self) != nil
        }

        private static func enclosing(_ node: Syntax) -> Swift::Bool {
            sequence(first: node, next: \.parent).dropFirst().contains { ancestor in
                guard isType(ancestor), let source = Lint.Word.source(in: ancestor.leadingTrivia) else { return false }
                return !source.isEmpty
            }
        }

        static func scan(_ tree: SourceFileSyntax, standards: Swift::Bool) -> (found: [Found], unsourced: [Syntax]) {
            var found: [Found] = []
            var unsourced: [Syntax] = []

            func admits(_ node: Syntax) -> Swift::Bool {
                guard let source = Lint.Word.source(in: node.leadingTrivia) else { return enclosing(node) }
                guard !source.isEmpty else {
                    unsourced.append(node)
                    return enclosing(node)
                }
                return true
            }

            Lint.Syntax.walk(in: tree) { node in
                if isType(node) {
                    _ = admits(node)
                } else if let function = node.as(FunctionDeclSyntax.self) {
                    let name = function.name.text
                    guard !builderMethods.contains(name), !admits(node) else { return .visitChildren }
                    if let word = members[name] { found.append((Syntax(function.name), name, word)) }
                    let isPublic = function.modifiers.contains {
                        $0.name.tokenKind == .keyword(.public) || $0.name.tokenKind == .keyword(.open)
                    }
                    for parameter in function.signature.parameterClause.parameters {
                        let label = parameter.firstName.text
                        if let word = labels[label] {
                            found.append((Syntax(parameter.firstName), label, word))
                        } else if isPublic, label != "_", let word = types[parameter.type.trimmedDescription] {
                            found.append((Syntax(parameter), "\(label): \(parameter.type.trimmedDescription)", word))
                        }
                    }
                } else if let variable = node.as(VariableDeclSyntax.self) {
                    guard !admits(node) else { return .visitChildren }
                    for binding in variable.bindings {
                        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                            let word = members[name]
                        else { continue }
                        found.append((Syntax(binding.pattern), name, word))
                    }
                } else if let enumCase = node.as(EnumCaseDeclSyntax.self) {
                    guard !admits(node), !standards else { return .visitChildren }
                    for element in enumCase.elements {
                        let name = element.name.text
                        if let word = cases[name] { found.append((Syntax(element.name), name, word)) }
                    }
                }
                return .visitChildren
            }
            return (found, unsourced)
        }
    }
#endif
