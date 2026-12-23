#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `stored task` = Lint.Rule(.`stored task`) { source in
            StoredTaskVisitor.found(in: source.tree).map { found in
                Lint.Rule.Site(
                    found.node,
                    here: "`\(found.owner)` stores `\(found.name)` and no `deinit` cancels it; add "
                        + "`deinit { \(found.name)?.cancel() }`."
                )
            }
        }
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
#endif
