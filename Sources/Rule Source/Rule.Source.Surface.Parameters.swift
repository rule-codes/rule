#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Source.Surface {
        struct Parameters {
            private(set) var keys: Swift.Set<Swift.String> = []
        }
    }

    extension Rule.Source.Surface.Parameters {
        init(of tree: Syntax) {
            read(tree)
        }

        private mutating func read(_ node: Syntax) {
            if let parameter = node.as(FunctionParameterSyntax.self), let key = Self.key(of: parameter) { keys.insert(key) }
            for child in node.children(viewMode: .sourceAccurate) { read(child) }
        }

        static func key(of parameter: FunctionParameterSyntax) -> Swift.String? {
            guard let list = parameter.parent?.as(FunctionParameterListSyntax.self),
                let place = list.firstIndex(of: parameter),
                let head = sequence(first: Syntax(list), next: \.parent).lazy.compactMap({ Self.head(of: $0) }).first
            else { return nil }
            let owner = Rule.Source.Surface.Conformances.owner(of: Syntax(parameter)) ?? ""
            let labels = list.map { "\($0.firstName.text):" }.joined()
            let type = Rule.Source.Surface.Walker.relative(Rule.Source.Surface.Walker.normalized(parameter.type), to: owner)
            return "\(owner)|\(head)(\(labels))|\(list.distance(from: list.startIndex, to: place)) \(type)"
        }

        private static func head(of node: Syntax) -> Swift.String? {
            if let function = node.as(FunctionDeclSyntax.self) { return "func \(function.name.text)" }
            if let initializer = node.as(InitializerDeclSyntax.self) { return "init\(initializer.optionalMark?.text ?? "")" }
            return node.is(SubscriptDeclSyntax.self) ? "subscript" : nil
        }
    }
#endif
