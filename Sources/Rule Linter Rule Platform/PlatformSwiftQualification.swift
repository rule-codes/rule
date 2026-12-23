#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `swift protocol qualification` = Lint.Rule(
            .`swift protocol qualification`,
            repair: { source in
                guard let contents = platformSwiftQualificationFixed(source) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            }
        ) { source in
            PlatformSwiftQualification.found(in: source.tree)
        }
    }

    @usableFromInline
    internal let platformSwiftQualificationShadowedProtocols: Swift::Set<Swift::String> = [
        "Sequence",
        "Collection",
        "Error",
    ]

    @usableFromInline
    internal let platformSwiftQualificationStdlibShadowingTypes: Swift::Set<Swift::String> = [
        "Set",
        "Array",
        "ArraySlice",
        "ContiguousArray",
        "Dictionary",
        "String",
        "Substring",
        "Optional",
        "Result",
        "Range",
        "ClosedRange",
        "CollectionOfOne",
        "EmptyCollection",
        "KeyValuePairs",
        "ReversedCollection",
        "UnsafePointer",
        "UnsafeMutablePointer",
        "UnsafeRawPointer",
        "UnsafeMutableRawPointer",
        "UnsafeBufferPointer",
        "UnsafeMutableBufferPointer",
    ]

    internal func platformSwiftQualificationIsInsideStdlibExtension(_ node: Syntax) -> Swift::Bool {
        var current: Syntax? = node.parent
        while let candidate = current {
            if let ext = candidate.as(ExtensionDeclSyntax.self) {
                if let identifier = ext.extendedType.as(IdentifierTypeSyntax.self),
                    platformSwiftQualificationStdlibShadowingTypes.contains(identifier.name.text)
                {
                    return true
                }
                if let member = ext.extendedType.as(MemberTypeSyntax.self),
                    platformSwiftQualificationStdlibShadowingTypes.contains(member.name.text),
                    let base = member.baseType.as(IdentifierTypeSyntax.self),
                    base.name.text == "Swift"
                {
                    return true
                }
                return false
            }
            current = candidate.parent
        }
        return false
    }

    internal func platformSwiftQualificationBareShadowedLeaves(
        in type: TypeSyntax
    ) -> [(name: Swift::String, position: AbsolutePosition)] {
        var results: [(name: Swift::String, position: AbsolutePosition)] = []
        var stack: [TypeSyntax] = [type]
        while let next = stack.popLast() {
            var current = next
            while let optional = current.as(OptionalTypeSyntax.self) {
                current = optional.wrappedType
            }
            while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                current = iuo.wrappedType
            }
            while let attributed = current.as(AttributedTypeSyntax.self) {
                current = attributed.baseType
            }
            if let composition = current.as(CompositionTypeSyntax.self) {
                for element in composition.elements {
                    stack.append(element.type)
                }
                continue
            }
            if let someAny = current.as(SomeOrAnyTypeSyntax.self) {
                stack.append(someAny.constraint)
                continue
            }
            if let identifier = current.as(IdentifierTypeSyntax.self) {
                let name = identifier.name.text
                if platformSwiftQualificationShadowedProtocols.contains(name), identifier.moduleSelector == nil {
                    results.append(
                        (name: name, position: identifier.name.positionAfterSkippingLeadingTrivia)
                    )
                }
                continue
            }
        }
        return results
    }

    internal enum PlatformSwiftQualification {}

    extension PlatformSwiftQualification {
        internal static func found(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let type = checked(node), !platformSwiftQualificationIsInsideStdlibExtension(node) else {
                    return .visitChildren
                }
                for leaf in platformSwiftQualificationBareShadowedLeaves(in: type) {
                    matches.append(Lint.Rule.Site(at: leaf.position))
                }
                return .visitChildren
            }
            return matches
        }

        private static func checked(_ node: Syntax) -> TypeSyntax? {
            if let node = node.as(InheritedTypeSyntax.self) { return node.type }
            if let node = node.as(GenericParameterSyntax.self) { return node.inheritedType }
            if let node = node.as(ConformanceRequirementSyntax.self) { return node.rightType }
            if let node = node.as(SomeOrAnyTypeSyntax.self) { return node.constraint }
            return nil
        }
    }
#endif
