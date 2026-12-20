public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `stored task` = Lint.Rule(
        id: "stored task",
        default: .warning,
        controls: [
            .init(
                id: "stored task never cancelled",
                source: "final class Sync {\n    var poll: Task<Void, Never>?\n    let watch = Task { await watch() }\n}",
                path: "Sources/Census/Sync.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "stored task cancelled in deinit",
                source: "final class Sync {\n    var poll: Task<Void, Never>?\n    deinit { poll?.cancel() }\n}\n"
                    + "struct Value { let task: Task<Void, Never> }",
                path: "Sources/Census/Sync.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            StoredTaskVisitor.found(in: source.tree).map { found in
                Lint.Scope.record(
                    at: found.node,
                    in: source,
                    severity: severity,
                    identifier: "stored task",
                    message: "[stored task] [IS6]: a class or actor that stores a `Task` cancels it in its "
                        + "`deinit`, so the work does not outlive its owner. `\(found.owner)` stores `\(found.name)` "
                        + "and no `deinit` cancels it; add `deinit { \(found.name)?.cancel() }`."
                )
            }
        }
    )
}

private enum StoredTaskVisitor {
}

extension StoredTaskVisitor {
    static func found(in tree: some SyntaxProtocol) -> [(node: Syntax, owner: Swift::String, name: Swift::String)] {
        var found: [(node: Syntax, owner: Swift::String, name: Swift::String)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let node = node.as(ClassDeclSyntax.self) {
                found += judge(node.memberBlock, owner: node.name.text)
            } else if let node = node.as(ActorDeclSyntax.self) {
                found += judge(node.memberBlock, owner: node.name.text)
            }
            return .visitChildren
        }
        return found
    }

    private static func judge(
        _ members: MemberBlockSyntax,
        owner: Swift::String
    ) -> [(node: Syntax, owner: Swift::String, name: Swift::String)] {
        var found: [(node: Syntax, owner: Swift::String, name: Swift::String)] = []
        let cancelled = members.members.compactMap { $0.decl.as(DeinitializerDeclSyntax.self) }
            .map { $0.body?.description ?? "" }.joined()
        for member in members.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                !variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) })
            else { continue }
            for binding in variable.bindings where binding.accessorBlock == nil {
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
                let type = binding.typeAnnotation?.type.trimmedDescription ?? ""
                let value = binding.initializer?.value.trimmedDescription ?? ""
                let task =
                    type == "Task" || type.hasPrefix("Task<") || type.hasPrefix("Task?")
                    || value.hasPrefix("Task {") || value.hasPrefix("Task(") || value.hasPrefix("Task.detached")
                guard task, !cancelled.contains(name + ".cancel()"), !cancelled.contains(name + "?.cancel()") else {
                    continue
                }
                found.append((Syntax(binding), owner, name))
            }
        }
        return found
    }
}
