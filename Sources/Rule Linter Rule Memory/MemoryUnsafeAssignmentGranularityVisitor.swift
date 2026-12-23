#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum MemoryUnsafeAssignmentGranularityVisitor {
    }

    extension MemoryUnsafeAssignmentGranularityVisitor {
        static func sites(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(SequenceExprSyntax.self, in: tree).flatMap(sites(of:))
        }

        private static func sites(of node: SequenceExprSyntax) -> [Lint.Rule.Site] {
            let elements = Array(node.elements)
            return elements.indices.dropLast().compactMap { index in
                guard index > elements.indices.startIndex, elements[index].is(AssignmentExprSyntax.self) else { return nil }
                let lhs = elements[index - 1]
                let rhs = elements[index + 1]
                guard !lhs.is(UnsafeExprSyntax.self), rhs.is(UnsafeExprSyntax.self),
                    memoryUnsafeAssignmentGranularityLHSIsUnsafeDestination(lhs)
                else { return nil }
                return Lint.Rule.Site(rhs, case: "uncovered destination")
            }
        }
    }
#endif
