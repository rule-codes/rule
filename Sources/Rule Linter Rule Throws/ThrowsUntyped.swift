public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `untyped throws` = Lint.Rule(.`untyped throws`, suppression: .next) { source in
        let path = source.file.name.id
        guard !(path.hasPrefix("Tests/") || path.contains("/Tests/")) else { return [] }
        return Lint.Syntax.collect(ThrowsClauseSyntax.self, in: source.tree, where: ThrowsUntyped.isReported)
            .map { Lint.Rule.Site($0) }
    }
}

@usableFromInline
internal let throwsConformanceForcedAllowlist: [(protocolSuffix: Swift::String, method: Swift::String)] = [
    (protocolSuffix: "TestScoping", method: "provideScope"),
    (protocolSuffix: "Encodable", method: "encode"),
    (protocolSuffix: "Decodable", method: "init(from:)"),
    (protocolSuffix: "KeyedEncodingContainerProtocol", method: "encode"),
    (protocolSuffix: "KeyedEncodingContainerProtocol", method: "encodeNil"),
    (protocolSuffix: "KeyedEncodingContainerProtocol", method: "encodeIfPresent"),
    (protocolSuffix: "KeyedEncodingContainerProtocol", method: "encodeConditional"),
    (protocolSuffix: "UnkeyedEncodingContainer", method: "encode"),
    (protocolSuffix: "UnkeyedEncodingContainer", method: "encodeNil"),
    (protocolSuffix: "UnkeyedEncodingContainer", method: "encodeConditional"),
    (protocolSuffix: "SingleValueEncodingContainer", method: "encode"),
    (protocolSuffix: "SingleValueEncodingContainer", method: "encodeNil"),
    (protocolSuffix: "KeyedDecodingContainerProtocol", method: "decode"),
    (protocolSuffix: "KeyedDecodingContainerProtocol", method: "decodeNil"),
    (protocolSuffix: "KeyedDecodingContainerProtocol", method: "decodeIfPresent"),
    (protocolSuffix: "KeyedDecodingContainerProtocol", method: "nestedContainer"),
    (protocolSuffix: "KeyedDecodingContainerProtocol", method: "nestedUnkeyedContainer"),
    (protocolSuffix: "KeyedDecodingContainerProtocol", method: "superDecoder"),
    (protocolSuffix: "UnkeyedDecodingContainer", method: "decode"),
    (protocolSuffix: "UnkeyedDecodingContainer", method: "decodeNil"),
    (protocolSuffix: "UnkeyedDecodingContainer", method: "decodeIfPresent"),
    (protocolSuffix: "UnkeyedDecodingContainer", method: "nestedContainer"),
    (protocolSuffix: "UnkeyedDecodingContainer", method: "nestedUnkeyedContainer"),
    (protocolSuffix: "UnkeyedDecodingContainer", method: "superDecoder"),
    (protocolSuffix: "SingleValueDecodingContainer", method: "decode"),
    (protocolSuffix: "SingleValueDecodingContainer", method: "decodeNil"),
    (protocolSuffix: "Decoder", method: "container"),
    (protocolSuffix: "Decoder", method: "unkeyedContainer"),
    (protocolSuffix: "Decoder", method: "singleValueContainer"),
    (protocolSuffix: "ExpressionMacro", method: "expansion"),
    (protocolSuffix: "DeclarationMacro", method: "expansion"),
    (protocolSuffix: "CodeItemMacro", method: "expansion"),
    (protocolSuffix: "AccessorMacro", method: "expansion"),
    (protocolSuffix: "MemberAttributeMacro", method: "expansion"),
    (protocolSuffix: "MemberMacro", method: "expansion"),
    (protocolSuffix: "PeerMacro", method: "expansion"),
    (protocolSuffix: "ConformanceMacro", method: "expansion"),
    (protocolSuffix: "ExtensionMacro", method: "expansion"),
    (protocolSuffix: "BodyMacro", method: "expansion"),
    (protocolSuffix: "PreambleMacro", method: "expansion"),
]

internal enum ThrowsUntyped {

}

extension ThrowsUntyped {

    static func isReported(_ node: ThrowsClauseSyntax) -> Swift::Bool {
        guard node.throwsSpecifier.tokenKind == .keyword(.throws) else { return false }
        if let type = node.type, !isAnyError(type) { return false }
        if node.type != nil, node.parent?.is(DoStmtSyntax.self) == true { return false }
        return !isConformanceForcedUntypedThrows(node) && !isTestScoped(node)
    }

    static func isAnyError(_ type: TypeSyntax) -> Swift::Bool {
        guard let some = type.as(SomeOrAnyTypeSyntax.self), some.someOrAnySpecifier.tokenKind == .keyword(.any)
        else { return false }
        if let identifier = some.constraint.as(IdentifierTypeSyntax.self) { return identifier.name.text == "Error" }
        if let member = some.constraint.as(MemberTypeSyntax.self), member.name.text == "Error",
            let base = member.baseType.as(IdentifierTypeSyntax.self)
        {
            return base.name.text == "Swift"
        }
        return false
    }

    static func isConformanceForcedUntypedThrows(_ node: ThrowsClauseSyntax) -> Swift::Bool {
        var enclosingSelector: Swift::String? = nil
        var enclosingSignature: FunctionSignatureSyntax? = nil
        var inheritedTypeSuffixes: Swift::Set<Swift::String> = []
        var cursor: Syntax? = node.parent
        while let current = cursor {
            if enclosingSelector == nil {
                if let function = current.as(FunctionDeclSyntax.self) {
                    enclosingSelector = function.name.text
                    enclosingSignature = function.signature
                } else if let initializer = current.as(InitializerDeclSyntax.self) {
                    enclosingSelector = throwsInitializerSelector(initializer)
                    enclosingSignature = initializer.signature
                }
            }
            if let clause = throwsInheritanceClause(of: current) {
                for inherited in clause.inheritedTypes {
                    inheritedTypeSuffixes.insert(throwsLastNameComponent(inherited.type))
                }
            }
            cursor = current.parent
        }
        guard let selector = enclosingSelector, let signature = enclosingSignature else {
            return false
        }
        guard
            node.position >= signature.position,
            node.endPosition <= signature.endPosition
        else {
            return false
        }
        for entry in throwsConformanceForcedAllowlist where entry.method == selector {
            if inheritedTypeSuffixes.contains(entry.protocolSuffix) { return true }
            if throwsIsCanonicalWitnessSignature(
                protocolSuffix: entry.protocolSuffix,
                parameters: signature.parameterClause.parameters
            ) {
                return true
            }
        }
        return false
    }

    static func isTestScoped(_ node: ThrowsClauseSyntax) -> Swift::Bool {
        var suiteExtensionTargets: [Swift::String] = []
        var cursor: Syntax? = node.parent
        var sourceFile: SourceFileSyntax? = nil
        while let current = cursor {
            if let function = current.as(FunctionDeclSyntax.self),
                Self.hasAttribute(function.attributes, named: "Test")
            {
                return true
            }
            if let decl = current.as(StructDeclSyntax.self),
                Self.hasAttribute(decl.attributes, named: "Suite")
            {
                return true
            }
            if let decl = current.as(EnumDeclSyntax.self),
                Self.hasAttribute(decl.attributes, named: "Suite")
            {
                return true
            }
            if let decl = current.as(ClassDeclSyntax.self),
                Self.hasAttribute(decl.attributes, named: "Suite")
            {
                return true
            }
            if let decl = current.as(ActorDeclSyntax.self),
                Self.hasAttribute(decl.attributes, named: "Suite")
            {
                return true
            }
            if let ext = current.as(ExtensionDeclSyntax.self) {
                suiteExtensionTargets.append(ext.extendedType.trimmedDescription)
            }
            if let file = current.as(SourceFileSyntax.self) {
                sourceFile = file
            }
            cursor = current.parent
        }
        guard !suiteExtensionTargets.isEmpty, let file = sourceFile else { return false }
        var suitePaths: [Swift::String] = []
        for statement in file.statements {
            Self.collectSuitePaths(from: Syntax(statement.item), prefix: "", into: &suitePaths)
        }
        for target in suiteExtensionTargets where suitePaths.contains(target) {
            return true
        }
        return false
    }

    static func hasAttribute(
        _ attributes: AttributeListSyntax,
        named name: Swift::String
    )
        -> Swift::Bool
    {
        for attribute in attributes {
            guard let attr = attribute.as(AttributeSyntax.self) else { continue }
            let attrName = attr.attributeName.trimmedDescription
            if attrName == name { return true }
            if attrName.hasSuffix(".\(name)") { return true }
        }
        return false
    }

    static func collectSuitePaths(
        from node: Syntax,
        prefix: Swift::String,
        into collected: inout [Swift::String]
    ) {
        func joined(_ name: Swift::String) -> Swift::String {
            prefix.isEmpty ? name : prefix + "." + name
        }
        if let ext = node.as(ExtensionDeclSyntax.self) {
            let path = joined(ext.extendedType.trimmedDescription)
            for member in ext.memberBlock.members {
                Self.collectSuitePaths(from: Syntax(member.decl), prefix: path, into: &collected)
            }
            return
        }
        var name: Swift::String? = nil
        var attributes: AttributeListSyntax? = nil
        var members: MemberBlockSyntax? = nil
        if let decl = node.as(StructDeclSyntax.self) {
            name = decl.name.text
            attributes = decl.attributes
            members = decl.memberBlock
        } else if let decl = node.as(EnumDeclSyntax.self) {
            name = decl.name.text
            attributes = decl.attributes
            members = decl.memberBlock
        } else if let decl = node.as(ClassDeclSyntax.self) {
            name = decl.name.text
            attributes = decl.attributes
            members = decl.memberBlock
        } else if let decl = node.as(ActorDeclSyntax.self) {
            name = decl.name.text
            attributes = decl.attributes
            members = decl.memberBlock
        }
        guard let name, let attributes, let members else { return }
        let path = joined(name)
        if Self.hasAttribute(attributes, named: "Suite") {
            collected.append(path)
        }
        for member in members.members {
            Self.collectSuitePaths(from: Syntax(member.decl), prefix: path, into: &collected)
        }
    }
}
