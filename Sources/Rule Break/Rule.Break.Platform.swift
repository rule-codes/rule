#if Command
    internal import Rule
    internal import SwiftOperators
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Break {
        package struct Platform: Sendable, Hashable {
            let system: Swift.String
            let architecture: Swift.String

            package init(system: Swift.String, architecture: Swift.String) {
                self.system = system
                self.architecture = architecture
            }
        }
    }

    extension Rule.Break.Platform {
        #if arch(arm64)
            private static let machine = "arm64"
        #else
            private static let machine = "x86_64"
        #endif

        package init() { self.init(system: "Linux") }

        package init(system: Swift.String) { self.init(system: system, architecture: Self.machine) }

        private static let libraries = [
            "Darwin": "macOS", "Glibc": "Linux", "Musl": "Linux", "Android": "Android", "Bionic": "Android", "WinSDK": "Windows", "ucrt": "Windows",
            "CRT": "Windows", "WASILibc": "WASI",
        ]

        private static let machines: Swift.Set<Swift.String> = ["simulator", "macCatalyst"]

        func compiled(_ node: IfConfigDeclSyntax) -> [IfConfigClauseSyntax] {
            var compiled: [IfConfigClauseSyntax] = []
            for clause in node.clauses {
                let known = clause.condition.map(holds) ?? true
                if known != false { compiled.append(clause) }
                if known == true { break }
            }
            return compiled
        }

        package func compiles(_ text: Swift.String) -> Swift.Bool {
            let tree = OperatorTable.standardOperators.foldAll(Parser.parse(source: text)) { _ in }
            guard let file = tree.as(SourceFileSyntax.self) else { return true }
            return holds(file.statements)
        }

        private func holds(_ items: CodeBlockItemListSyntax) -> Swift.Bool {
            items.contains { item in
                guard let conditional = item.item.as(IfConfigDeclSyntax.self) else { return true }
                return compiled(conditional).contains { clause in
                    guard let elements = clause.elements else { return false }
                    return elements.as(CodeBlockItemListSyntax.self).map(holds) ?? true
                }
            }
        }

        private func holds(_ condition: ExprSyntax) -> Swift.Bool? {
            if let literal = condition.as(BooleanLiteralExprSyntax.self) { return literal.literal.tokenKind == .keyword(.true) }
            if let tuple = condition.as(TupleExprSyntax.self), let only = tuple.elements.first, tuple.elements.count == 1 { return holds(only.expression) }
            if let prefix = condition.as(PrefixOperatorExprSyntax.self), prefix.operator.text == "!" { return holds(prefix.expression).map { !$0 } }
            if let infix = condition.as(InfixOperatorExprSyntax.self), let sign = infix.operator.as(BinaryOperatorExprSyntax.self)?.operator.text {
                guard sign == "&&" || sign == "||" else { return nil }
                let sides = [holds(infix.leftOperand), holds(infix.rightOperand)]
                let deciding = sign == "||"
                if sides.contains(deciding) { return deciding }
                return sides.contains(nil) ? nil : !deciding
            }
            guard let call = condition.as(FunctionCallExprSyntax.self), let given = call.arguments.first?.expression.trimmedDescription else { return nil }
            switch call.calledExpression.trimmedDescription {
            case "os": return given == system
            case "arch": return given == architecture
            case "targetEnvironment": return Self.machines.contains(given) ? false : nil
            case "canImport": return Self.libraries[given].flatMap { $0 == system ? nil : false }
            default: return nil
            }
        }
    }
#endif
