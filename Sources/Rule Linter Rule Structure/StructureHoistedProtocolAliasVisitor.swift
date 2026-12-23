#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `hoisted protocol alias` = Lint.Rule(.`hoisted protocol alias`) { source in
            StructureHoistedProtocolAliasVisitor().matches(in: source.tree)
        }
    }

    internal func structureHoistedProtocolAliasIsSelfProtocolConformance(
        extendedName: Swift::String,
        inheritedName: Swift::String
    ) -> Swift::Bool {
        return inheritedName == "\(extendedName).Protocol"
    }

    internal struct StructureHoistedProtocolAliasVisitor {}

    extension StructureHoistedProtocolAliasVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(ExtensionDeclSyntax.self, in: tree).flatMap(records)
        }

        private func records(_ node: ExtensionDeclSyntax) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            guard
                let extendedName = structureDottedName(
                    of: node.extendedType
                )
            else {
                return []
            }
            guard let inheritance = node.inheritanceClause else {
                return []
            }
            for inherited in inheritance.inheritedTypes {
                guard
                    let inheritedName = structureDottedName(
                        of: inherited.type
                    )
                else { continue }
                guard
                    structureHoistedProtocolAliasIsSelfProtocolConformance(
                        extendedName: extendedName,
                        inheritedName: inheritedName
                    )
                else { continue }
                matches.append(Lint.Rule.Site(inherited.type))
            }
            return matches
        }
    }
#endif
