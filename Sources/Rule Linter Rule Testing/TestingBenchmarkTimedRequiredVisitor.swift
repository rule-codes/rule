#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `benchmark timed required` = Lint.Rule(.`benchmark timed required`) { source in
            TestingBenchmarkTimedRequiredVisitor().matches(in: source.tree)
        }
    }

    internal func testingBenchmarkAttributeMentionsTimed(_ attribute: AttributeSyntax) -> Swift::Bool {
        guard case .argumentList(let arguments) = attribute.arguments else { return false }
        for argument in arguments {
            guard let call = argument.expression.as(FunctionCallExprSyntax.self) else { continue }
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self) else { continue }
            if member.declName.baseName.text == "timed" {
                return true
            }
        }
        return false
    }

    internal struct TestingBenchmarkTimedRequiredVisitor {}

    extension TestingBenchmarkTimedRequiredVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree).compactMap(match)
        }

        private func performanceSuites(around node: Syntax) -> [Trivia] {
            var suites: [Trivia] = []
            var current = node.parent
            while let candidate = current {
                if let declaration = candidate.as(StructDeclSyntax.self), declaration.name.text == "Performance" {
                    suites.append(declaration.leadingTrivia)
                } else if let declaration = candidate.as(ExtensionDeclSyntax.self),
                    let last = declaration.extendedType.trimmedDescription.split(separator: ".").last,
                    Swift::String(last) == "Performance"
                {
                    suites.append(declaration.leadingTrivia)
                }
                current = candidate.parent
            }
            return suites
        }

        private func testAttribute(_ attributes: AttributeListSyntax) -> AttributeSyntax? {
            for attribute in attributes {
                guard let attr = attribute.as(AttributeSyntax.self) else { continue }
                let attributeName = attr.attributeName.trimmedDescription
                if attributeName == "Test" || attributeName.hasSuffix(".Test") { return attr }
            }
            return nil
        }

        private func citesVariant(_ trivia: Trivia) -> Swift::Bool {
            for piece in trivia {
                switch piece {
                case .lineComment(let text), .blockComment(let text),
                    .docLineComment(let text), .docBlockComment(let text):
                    if text.contains("[BENCH-003]") { return true }

                default:
                    continue
                }
            }
            return false
        }

        private func match(_ node: FunctionDeclSyntax) -> Lint.Rule.Site? {
            let suites = performanceSuites(around: Syntax(node))
            guard !suites.isEmpty else { return nil }
            guard !suites.contains(where: citesVariant) else { return nil }
            guard let attribute = testAttribute(node.attributes) else { return nil }
            if citesVariant(node.leadingTrivia) { return nil }
            guard !testingBenchmarkAttributeMentionsTimed(attribute) else { return nil }
            return Lint.Rule.Site(node.name)
        }
    }
#endif
