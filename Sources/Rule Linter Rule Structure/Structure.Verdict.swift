public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `extension file naming` = Lint.Rule(
        id: "extension file naming",
        default: .warning,
        controls: [
            .init(
                id: "extension file naming upstream licensed package",
                source: "extension Array.Dynamic { func iterate() {} }",
                path: "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                expectation: .clean,
                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
            ),
            .init(
                id: "extension file naming agpl with upstream notice",
                source: "extension Array.Dynamic { func iterate() {} }",
                path: "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                expectation: .findings(1),
                license: .text(agpl + "\n\nCopyright (c) 2019 Point-Free, Inc.\n\nPermission is hereby granted")
            ),
            .init(
                id: "extension file naming own licensed package",
                source: "extension Array.Dynamic { func iterate() {} }",
                path: "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                expectation: .findings(1),
                license: .text("MIT License\n\nCopyright (c) 2026 Swift Institute\n\nPermission is hereby granted")
            ),
            .init(
                id: "extension file naming own module selector",
                source: "extension Cyclic::Cyclic.Group { func iterate() {} }",
                path: "Sources/Structure Core/Cyclic.Group.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming module selector own file",
                source: "extension Swift::Array { func iterate() {} }",
                path: "Sources/Structure Core/Swift.Array.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming member own file",
                source: "extension Array.Dynamic { func iterate() {} }",
                path: "Sources/Structure Core/Array.Dynamic.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming generic specialisation own file",
                source: "extension Binding<Reminder> { func dueOn() {} }",
                path: "Sources/Structure Core/Binding<Reminder>.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming member topic",
                source: "extension Array.Dynamic { func iterate() {} }",
                path: "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "extension file naming conversion after plus",
                source: "extension Algebra.Magma { init(_ group: Algebra.Group<Element>) {} }",
                path: "Sources/Algebra Group/Algebra.Group+Algebra.Magma.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "extension file naming standard-library protocol after plus",
                source: "extension Array.Dynamic: Sendable {}",
                path: "Sources/Structure Core/Array.Dynamic+Sendable.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming static member in backticks",
                source: "extension Lint.Rule { static let `concurrency example` = 1 }",
                path: "Sources/Structure Core/Lint.Rule.`concurrency example`.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming dotted name of no type",
                source: "extension Lint.Rule { static let `concurrency example` = 1 }",
                path: "Sources/Structure Core/Lint.Rule.Concurrency.Example.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "extension file naming suppression-only where clause",
                source: "extension Array.Dynamic where Element: ~Copyable & ~Escapable { func iterate() {} }",
                path: "Sources/Structure Core/Array.Dynamic.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming hoisted base under its public path",
                source: "extension __HashIndexed: Buffer.`Protocol` where Dense: ~Copyable {}",
                path: "Sources/Structure Core/Hash.Indexed+Buffer.Protocol.swift",
                expectation: .clean
            ),
            .init(
                id: "extension file naming test scope",
                source: "extension Array.Dynamic { func iterate() {} }",
                path: "Tests/Structure Tests/Array.Dynamic.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Manifest.isUpstream(source.index.license) { return [] }
            let path = source.file.name.path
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
            return structureExtensionFileNamingFindings(
                path: path,
                source: source.file,
                severity: severity,
                converter: source.converter,
                tree: source.tree
            )
        },
        repair: { source in structureExtensionFileNamingRepair(source) }
    )
}

private func structureExtensionFileNamingFindings(
    path: Swift::String,
    source: Source.File,
    severity: Diagnostic.Severity,
    converter: SourceLocationConverter,
    tree: SourceFileSyntax
) -> [Diagnostic.Record] {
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
    guard verdict != .lawful else { return [] }

    let anchor = collector.extensions.first.map { Syntax($0.extendedType) } ?? Syntax(tree.statements)
    let location = converter.location(for: anchor.positionAfterSkippingLeadingTrivia)
    return [
        Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "extension file naming",
            message: structureExtensionFileNamingMessage(basename: basename, verdict: verdict)
        )
    ]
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

internal func structureExtensionFileNamingMessage(
    basename: Swift::String,
    verdict: Structure.Verdict
) -> Swift::String {
    let lead = "[extension file naming] [API-IMPL-007]: file '\(basename).swift' "
    switch verdict {
    case .lawful:
        return ""

    case .mixed(let bases):
        let sorted = bases.sorted().joined(separator: "', '")
        return lead + "mixes extensions on different base types ('\(sorted)'); a mixed-base extension "
            + "file has no lawful name — split into one file per base type."

    case .discriminator(let base):
        return lead + "must use the '\(base) where <discriminator>.swift' shape"

    case .conformance(let base, let conformance):
        let named = conformance.map { "'\(base)+\($0).swift' for the protocol it adopts, or " } ?? ""
        return lead + "must be named \(named)'\(base).swift' for the type it holds; a '+' names "
            + "only a protocol that the file makes the type adopt"

    case .member(let base, let member):
        let named = member.map { "'\(base).`\($0)`.swift' for the first static member it declares, or " } ?? ""
        return lead + "must be named \(named)'\(base).swift' for the type it holds; a name in "
            + "backticks is the first static member the file declares in that type"

    case .ownFile(let base):
        return lead + "names no type that it declares or extends; name it '\(base).swift' for the type "
            + "it holds (a generic specialisation keeps its arguments, e.g. 'Binding<Reminder>.swift'), "
            + "or, to split it further, for the first static member it declares in backticks"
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
