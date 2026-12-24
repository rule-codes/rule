#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `task sleep` = Lint.Rule(.`task sleep`, suppression: .next) { source in
            let path = source.file.name.id
            let isSource = path.hasPrefix("Sources/") || path.contains("/Sources/")
            let isTest = path.hasPrefix("Tests/") || path.contains("/Tests/")
            let components = path.split(separator: "/")
            let isLive = isTest && components.dropLast().contains { $0.hasSuffix(" Live Tests") }
            guard isSource || isTest, !isLive else {
                return []
            }
            let index = source.index
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).compactMap { node in
                idiomTaskSleepCase(for: node, isSource: isSource, index: index).map { name in
                    Lint.Rule.Site(node, case: name)
                }
            }
        }
    }

    private let idiomYieldingProtocols: Swift::Set<Swift::String> = [
        "AsyncSequence", "AsyncIteratorProtocol", "Executor", "SerialExecutor", "TaskExecutor",
    ]

    private func idiomTaskSleepCase(
        for node: FunctionCallExprSyntax,
        isSource: Swift::Bool,
        index: Lint.Source.Index
    ) -> Swift::String? {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
        else { return nil }
        switch member.declName.baseName.text {
        case "sleep" where isSource && (base == "Task" || base == "Thread"):
            return "sleep"

        case "yield"
        where base == "Task" && !idiomRunsOnAPreferredExecutor(Syntax(node))
            && !(isSource && idiomImplementsYieldingProtocol(Syntax(node), index: index)):
            return "yield"

        default:
            return nil
        }
    }

    private func idiomRunsOnAPreferredExecutor(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current, !candidate.is(ClosureExprSyntax.self) {
            current = candidate.parent
        }
        var holder = current?.parent
        while let candidate = holder, !candidate.is(FunctionCallExprSyntax.self) {
            guard candidate.is(LabeledExprSyntax.self) || candidate.is(LabeledExprListSyntax.self) else { return false }
            holder = candidate.parent
        }
        return holder?.as(FunctionCallExprSyntax.self)?.arguments
            .contains { $0.label?.text == "executorPreference" } == true
    }

    private func idiomImplementsYieldingProtocol(_ node: Syntax, index: Lint.Source.Index) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let declared = Lint.Scope.Declaration.implementation(candidate) {
                let written =
                    declared.inheritanceClause?.inheritedTypes.map { inherited in
                        inherited.type.trimmedDescription.split(separator: ".").last.map(Swift::String.init) ?? ""
                    } ?? []
                let conformances = Swift::Set(written).union(index.protocols(reachableFrom: Lint.Scope.Declaration.written(declared)))
                if !conformances.isDisjoint(with: idiomYieldingProtocols) { return true }
            }
            current = candidate.parent
        }
        return false
    }
#endif
