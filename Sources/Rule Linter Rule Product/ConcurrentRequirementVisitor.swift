#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `concurrent requirement` = Lint.Rule(.`concurrent requirement`) { source in
            ConcurrentRequirementVisitor.found(in: source.tree).map { found in
                Lint.Rule.Site(
                    found.node,
                    here: "`\(found.name)` is `@concurrent`; take the attribute off the requirement, and put it on the "
                        + "implementation that needs it."
                )
            }
        }
    }

    private enum ConcurrentRequirementVisitor {
    }

    extension ConcurrentRequirementVisitor {
        static func found(in tree: some SyntaxProtocol) -> [(node: Syntax, name: Swift::String)] {
            let contracts = Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: tree,
                where: { node in
                    node.attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Interface" }
                }
            )
            return contracts.flatMap { node in
                node.memberBlock.members.compactMap { $0.decl.as(ProtocolDeclSyntax.self) }.flatMap { requirements in
                    requirements.memberBlock.members.compactMap { requirement -> (node: Syntax, name: Swift::String)? in
                        guard let function = requirement.decl.as(FunctionDeclSyntax.self),
                            let attribute = function.attributes.first(where: {
                                $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "concurrent"
                            })
                        else { return nil }
                        return (Syntax(attribute), function.name.text)
                    }
                }
            }
        }
    }
#endif
