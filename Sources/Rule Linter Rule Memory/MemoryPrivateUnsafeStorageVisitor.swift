#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `unsafe storage visibility` = Lint.Rule(.`unsafe storage visibility`) { source in
            MemoryPrivateUnsafeStorageVisitor.found(in: source.tree)
        }
    }

    @usableFromInline
    internal let `unsafe pointer types`: Swift::Set<Swift::String> = [
        "UnsafePointer",
        "UnsafeMutablePointer",
        "UnsafeRawPointer",
        "UnsafeMutableRawPointer",
        "UnsafeBufferPointer",
        "UnsafeMutableBufferPointer",
        "UnsafeRawBufferPointer",
        "UnsafeMutableRawBufferPointer",
    ]

    internal func isUnsafePointerType(_ type: TypeSyntax) -> Bool {
        var current = type
        while let optional = current.as(OptionalTypeSyntax.self) {
            current = optional.wrappedType
        }
        while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            current = iuo.wrappedType
        }
        while let attributed = current.as(AttributedTypeSyntax.self) {
            current = attributed.baseType
        }
        if let identifier = current.as(IdentifierTypeSyntax.self) {
            return `unsafe pointer types`.contains(identifier.name.text)
        }
        if let member = current.as(MemberTypeSyntax.self) {
            return `unsafe pointer types`.contains(member.name.text)
        }
        return false
    }

    internal enum MemoryPrivateUnsafeStorageVisitor {
    }

    extension MemoryPrivateUnsafeStorageVisitor {

        static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(
                VariableDeclSyntax.self,
                in: tree,
                where: { node in
                    hasPublicModifier(node.modifiers) && !hasUnsafeAttribute(node.attributes)
                }
            )
            .flatMap { node in
                node.bindings.compactMap { binding -> Lint.Rule.Site? in
                    guard let typeAnnotation = binding.typeAnnotation,
                        isUnsafePointerType(typeAnnotation.type)
                    else { return nil }
                    return Lint.Rule.Site(binding.pattern)
                }
            }
        }

        private static func hasPublicModifier(_ modifiers: DeclModifierListSyntax) -> Bool {
            modifiers.contains { modifier in
                switch modifier.name.tokenKind {
                case .keyword(.public), .keyword(.open): return true
                default: return false
                }
            }
        }

        private static func hasUnsafeAttribute(_ attributes: AttributeListSyntax) -> Bool {
            attributes.contains { attribute in
                attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "unsafe"
            }
        }
    }
#endif
