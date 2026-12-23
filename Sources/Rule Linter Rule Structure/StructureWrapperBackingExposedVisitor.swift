#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `wrapper backing exposed` = Lint.Rule(.`wrapper backing exposed`) { source in
            StructureWrapperBackingExposedVisitor(index: source.index).matches(in: source.tree)
        }
    }

    internal let structureWrapperBackingExposedTrackedNames: Swift::Set<Swift::String> = [
        "_backing",
        "_wrapped",
        "_underlying",
    ]

    internal func structureWrapperBackingExposedHasPrivateOrFilePrivate(
        _ modifiers: DeclModifierListSyntax
    ) -> Swift::Bool {
        for modifier in modifiers {
            switch modifier.name.tokenKind {
            case .keyword(.private), .keyword(.fileprivate):
                if modifier.detail == nil {
                    return true
                }

            default:
                continue
            }
        }
        return false
    }

    internal func structureWrapperBackingExposedHasUsableFromInline(
        _ attributes: AttributeListSyntax
    )
        -> Swift::Bool
    {
        for attribute in attributes {
            guard let attr = attribute.as(AttributeSyntax.self) else { continue }
            if attr.attributeName.trimmedDescription == "usableFromInline" {
                return true
            }
        }
        return false
    }

    internal struct StructureWrapperBackingExposedVisitor {
        let index: Lint.Source.Index
    }

    extension StructureWrapperBackingExposedVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(VariableDeclSyntax.self, in: tree).compactMap(match)
        }

        private static func isInsideType(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if Lint.Scope.Declaration.implementation(candidate) != nil { return true }
                current = candidate.parent
            }
            return false
        }

        private func witnessesRequirement(_ name: Swift::String, _ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                let owner: Swift::String? =
                    if let decl = candidate.as(ExtensionDeclSyntax.self) {
                        decl.extendedType.trimmedDescription
                    } else if let decl = candidate.as(StructDeclSyntax.self) {
                        decl.name.text
                    } else if let decl = candidate.as(EnumDeclSyntax.self) {
                        decl.name.text
                    } else if let decl = candidate.as(ClassDeclSyntax.self) {
                        decl.name.text
                    } else {
                        nil
                    }
                if let owner { return index.witnesses(requirement: name, on: owner) }
                current = candidate.parent
            }
            return false
        }

        private func match(_ node: VariableDeclSyntax) -> Lint.Rule.Site? {
            guard Self.isInsideType(Syntax(node)) else { return nil }
            if structureWrapperBackingExposedHasPrivateOrFilePrivate(node.modifiers) {
                return nil
            }
            if structureWrapperBackingExposedHasUsableFromInline(node.attributes) {
                return nil
            }
            for binding in node.bindings {
                guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self) else {
                    continue
                }
                guard
                    structureWrapperBackingExposedTrackedNames.contains(
                        identifier.identifier.text
                    )
                else { continue }
                guard !witnessesRequirement(identifier.identifier.text, Syntax(node)) else { continue }
                return Lint.Rule.Site(node.bindingSpecifier)
            }
            return nil
        }
    }
#endif
