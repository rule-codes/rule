#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Composition.Workspace.Gate {
        final class Visitor: SyntaxVisitor {
            let gate: Rule.Composition.Workspace.Gate
            var depth = 0
            var shut = 0
            var open = 0

            init(gate: Rule.Composition.Workspace.Gate) {
                self.gate = gate
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
                var isDecided = false
                for clause in node.clauses {
                    let value = clause.condition.map { gate.holds($0) } ?? true
                    let isShut = isDecided || value == false
                    depth += isShut ? 1 : 0
                    if let elements = clause.elements { walk(elements) }
                    depth -= isShut ? 1 : 0
                    isDecided = isDecided || value == true
                }
                return .skipChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                let isMarked = node.attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Test" }
                if isMarked || node.name.text.starts(with: #/test[A-Z_]/#) {
                    if depth > 0 { shut += 1 } else { open += 1 }
                }
                return .visitChildren
            }
        }
    }
#endif
