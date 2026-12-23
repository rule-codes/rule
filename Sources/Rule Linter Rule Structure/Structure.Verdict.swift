public import Lint
internal import Rule_Definitions
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `extension file naming` = Lint.Rule(
        .`extension file naming`,
        repair: { source in structureExtensionFileNamingRepair(source) }
    ) { source in
        if Manifest.isUpstream(source.index.license) { return [] }
        let path = source.file.name.id
        guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
            return []
        }
        for excluded in ["Tests", "Experiments", "Examples"] {
            if path == excluded
                || path.hasPrefix("\(excluded)/")
                || path.contains("/\(excluded)/")
            {
                return []
            }
        }
        if structureIsEntryPointFile(source) { return [] }
        return structureExtensionFileNamingSites(path: path, tree: source.tree)
    }
}

private func structureExtensionFileNamingSites(path: Swift::String, tree: SourceFileSyntax) -> [Lint.Rule.Site] {
    let filename: Swift::String =
        if let slashIndex = path.lastIndex(of: "/") {
            Swift::String(path[path.index(after: slashIndex)...])
        } else {
            path
        }
    guard filename.hasSuffix(".swift") else { return [] }
    let basename = Swift::String(filename.dropLast(".swift".count))
    guard structureFileNameNestedPathMismatch(basename: filename, tree: tree) == nil else { return [] }

    let collector = StructureExtensionFileNamingCollector(tree)
    let verdict = structureExtensionFileNamingVerdict(basename: basename, collector: collector)
    guard let found = structureExtensionFileNamingCase(verdict) else { return [] }

    let anchor = collector.extensions.first.map { Syntax($0.extendedType) } ?? Syntax(tree.statements)
    var values = found.values
    values["file"] = basename
    return [Lint.Rule.Site(anchor, case: found.name, values)]
}

extension Structure {
    internal enum Verdict: Equatable {
        case lawful
        case mixed(bases: Swift::Set<Swift::String>)
        case conformance(base: Swift::String, conformance: Swift::String?)
        case discriminator(base: Swift::String)
        case member(base: Swift::String, member: Swift::String?)
        case ownFile(base: Swift::String)
    }
}

internal func structureExtensionFileNamingVerdict(
    basename: Swift::String,
    collector: StructureExtensionFileNamingCollector
) -> Structure.Verdict {
    let extensions = collector.extensions
    var bases: [Swift::String] = []
    for extensionDecl in extensions {
        let key = structureExtensionFileNamingBaseKey(extensionDecl.extendedType)
        if !bases.contains(key) { bases.append(key) }
    }
    guard let base = collector.declared.first ?? bases.first else { return .lawful }
    if collector.declared.isEmpty, bases.count > 1 { return .mixed(bases: Swift::Set(bases)) }

    let types = collector.declared + collector.others + bases.filter { !collector.declared.contains($0) }
    let hoisted = types.contains { type in type.split(separator: ".").contains { $0.hasPrefix("__") } }
    func names(_ candidate: Substring) -> Swift::Bool {
        hoisted || types.contains { $0 == candidate }
    }
    let conformances = collector.conformances.filter { $0.type == base }.map(\.name)

    if collector.declared.isEmpty, structureExtensionFileNamingHasCondition(extensions),
        !extensions.contains(where: { $0.inheritanceClause != nil })
    {
        let prefix = "\(base) where "
        if basename.hasPrefix(prefix), basename.count > prefix.count { return .lawful }
        if hoisted, let range = basename.range(of: " where "), range.lowerBound > basename.startIndex,
            range.upperBound < basename.endIndex
        {
            return .lawful
        }
        return .discriminator(base: base)
    }

    if let plus = basename.firstIndex(of: "+"), plus > basename.startIndex {
        let owner = basename[..<plus]
        let candidate = Swift::String(basename[basename.index(after: plus)...])
        let adopted = collector.conformances.contains { conformance in
            (hoisted || conformance.type == owner)
                && structureExtensionFileNamingConformanceMatches(candidate: candidate, conformance: conformance.name)
        }
        if names(owner), adopted { return .lawful }
        return .conformance(base: base, conformance: conformances.first)
    }

    let firstStatic = collector.statics.first { $0.type == base }?.name
    if basename.hasSuffix("`"), let tick = basename.range(of: ".`"), tick.lowerBound > basename.startIndex {
        let owner = basename[..<tick.lowerBound]
        let member = basename[tick.upperBound..<basename.index(before: basename.endIndex)]
        let first = collector.statics.first { $0.type == owner }?.name
        if names(owner), let first, first == member { return .lawful }
        return .member(base: base, member: firstStatic)
    }

    if names(basename[...]) { return .lawful }
    if collector.declared.contains(where: { basename.hasSuffix(".\($0)") }) { return .lawful }
    if !extensions.isEmpty,
        extensions.allSatisfy({ structureModuleSpelling($0.extendedType.trimmedDescription) == basename })
    {
        return .lawful
    }
    if !conformances.isEmpty { return .conformance(base: base, conformance: conformances.first) }
    if let firstStatic { return .member(base: base, member: firstStatic) }
    return .ownFile(base: base)
}

private func structureExtensionFileNamingCase(
    _ verdict: Structure.Verdict
) -> (name: Swift::String, values: [Swift::String: Swift::String])? {
    switch verdict {
    case .lawful:
        nil

    case .mixed(let bases):
        ("mixed", ["bases": bases.sorted().joined(separator: "', '")])

    case .discriminator(let base):
        ("discriminator", ["base": base])

    case .conformance(let base, let conformance):
        if let conformance {
            ("conformance", ["base": base, "conformance": conformance])
        } else {
            ("no conformance", ["base": base])
        }

    case .member(let base, let member):
        if let member {
            ("member", ["base": base, "member": member])
        } else {
            ("no member", ["base": base])
        }

    case .ownFile(let base):
        ("own file", ["base": base])
    }
}

private func structureExtensionFileNamingHasCondition(_ extensions: [ExtensionDeclSyntax]) -> Swift::Bool {
    extensions.contains {
        guard let clause = $0.genericWhereClause else { return false }
        return !structureExtensionFileNamingIsSuppressionOnly(clause)
    }
}

private func structureExtensionFileNamingIsSuppressionOnly(
    _ clause: GenericWhereClauseSyntax
) -> Swift::Bool {
    clause.requirements.allSatisfy { requirement in
        guard case .conformanceRequirement(let conformance) = requirement.requirement else {
            return false
        }
        let right = conformance.rightType
        if right.is(SuppressedTypeSyntax.self) { return true }
        guard let composition = right.as(CompositionTypeSyntax.self) else { return false }
        return composition.elements.allSatisfy { $0.type.is(SuppressedTypeSyntax.self) }
    }
}

private func structureExtensionFileNamingConformanceMatches(
    candidate: Swift::String,
    conformance: Swift::String
) -> Swift::Bool {
    if candidate == conformance { return true }
    return conformance.hasSuffix(".\(candidate)")
}

internal func structureExtensionFileNamingIsPrimaryTypeDecl(_ decl: DeclSyntax) -> Swift::Bool {
    decl.is(StructDeclSyntax.self)
        || decl.is(ClassDeclSyntax.self)
        || decl.is(EnumDeclSyntax.self)
        || decl.is(ActorDeclSyntax.self)
        || decl.is(ProtocolDeclSyntax.self)
}
