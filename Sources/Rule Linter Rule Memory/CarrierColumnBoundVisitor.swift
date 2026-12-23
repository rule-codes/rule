#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `carrier column bound` = Lint.Rule(.`carrier column bound`) { source in
            CarrierColumnBoundVisitor.found(in: source.tree)
        }
    }

    internal enum CarrierColumnBoundVisitor {
    }

    extension CarrierColumnBoundVisitor {

        private static let storageAxis: Swift::String = "S"

        private static let carrierFamilyRoots: Swift::Set<Swift::String> = [
            "Array", "Fixed", "Queue", "Deque", "SlotMap", "Stack", "Heap",
            "Tree", "Hash", "Set", "Dictionary", "Slab", "List", "Bitset",
        ]

        private static let capabilityBases: Swift::Set<Swift::String> = [
            "Store", "Buffer", "Storage",
        ]

        static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: tree,
                where: { node in
                    isPublic(node.modifiers) && isTowerCarrier(node) && columnHasCapabilityBound(node)
                }
            ).map { Lint.Rule.Site($0.name) }
        }

        private static func isPublic(_ modifiers: DeclModifierListSyntax) -> Swift::Bool {
            modifiers.contains { $0.name.text == "public" }
        }

        private static func isTowerCarrier(_ node: StructDeclSyntax) -> Swift::Bool {
            if node.name.text.hasPrefix("__") { return true }
            guard let root = rootNamespace(of: node) else { return false }
            return Self.carrierFamilyRoots.contains(root)
        }

        private static func columnHasCapabilityBound(_ node: StructDeclSyntax) -> Swift::Bool {
            if let parameters = node.genericParameterClause?.parameters {
                for parameter in parameters
                where stripBackticks(parameter.name.text) == Self.storageAxis {
                    if let inherited = parameter.inheritedType,
                        typeReferencesCapabilityProtocol(inherited)
                    {
                        return true
                    }
                }
            }
            if let requirements = node.genericWhereClause?.requirements {
                for requirement in requirements {
                    guard case .conformanceRequirement(let conformance) = requirement.requirement
                    else { continue }
                    guard leafName(of: conformance.leftType) == Self.storageAxis else { continue }
                    if typeReferencesCapabilityProtocol(conformance.rightType) {
                        return true
                    }
                }
            }
            return false
        }

        private static func typeReferencesCapabilityProtocol(_ type: TypeSyntax) -> Swift::Bool {
            if let composition = type.as(CompositionTypeSyntax.self) {
                return composition.elements.contains {
                    typeReferencesCapabilityProtocol($0.type)
                }
            }
            if let member = type.as(MemberTypeSyntax.self) {
                let memberLeaf = stripBackticks(member.name.text)
                if memberLeaf == "Protocol",
                    let base = baseIdentifier(of: member.baseType),
                    Self.capabilityBases.contains(base)
                {
                    return true
                }
                return false
            }
            return false
        }

        private static func rootNamespace(of node: StructDeclSyntax) -> Swift::String? {
            var outermost: Swift::String? = node.name.text
            var current: Syntax? = node.parent
            while let ancestor = current {
                if let ext = ancestor.as(ExtensionDeclSyntax.self) {
                    outermost = baseIdentifier(of: ext.extendedType)
                } else if let nominal = Lint.Scope.Declaration.nominal(ancestor) {
                    outermost = nominal.name.text
                }
                current = ancestor.parent
            }
            return outermost.map(stripBackticks)
        }

        private static func baseIdentifier(of type: TypeSyntax) -> Swift::String? {
            if let member = type.as(MemberTypeSyntax.self) {
                return baseIdentifier(of: member.baseType)
            }
            if let identifier = type.as(IdentifierTypeSyntax.self) {
                return stripBackticks(identifier.name.text)
            }
            return nil
        }

        private static func leafName(of type: TypeSyntax) -> Swift::String {
            if let identifier = type.as(IdentifierTypeSyntax.self) {
                return stripBackticks(identifier.name.text)
            }
            return ""
        }

        private static func stripBackticks(_ text: Swift::String) -> Swift::String {
            var result = text
            if result.hasPrefix("`") { result.removeFirst() }
            if result.hasSuffix("`") { result.removeLast() }
            return result
        }
    }
#endif
