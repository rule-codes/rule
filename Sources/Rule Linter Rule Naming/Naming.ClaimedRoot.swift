public import Lint
public import Package
internal import SwiftSyntax

extension Lint.Rule {
    /// This rule without its findings on the root a package's name claims, spelled out as one word: a package named
    /// for a spelled-out concept with an acronym declares `public enum DomainNameSystem` at the path
    /// `domain-name-system` claims, with `public typealias DNS = DomainNameSystem`, and names its files
    /// `DomainNameSystem.*.swift`. Only `compound type name`'s finding on a top-level type whose name claims `claim`
    /// and `path name grammar`'s finding on the first segment of a file name that is that name are left out; the same
    /// name nested in another type, later in a file name, or run into another word is still found.
    public func `sparing claimed root`(_ claim: Package.Concept) -> Lint.Rule {
        Lint.Rule(
            id: id,
            default: severity.default,
            suppression: suppression,
            controls: controls,
            observe: { (source: borrowing Lint.Source.Parsed, severity) in
                let observation = self.observe(source, severity)
                guard !observation.findings.isEmpty else { return observation }
                let roots = Naming.ClaimedRoot.positions(of: claim, in: source)
                let message = Naming.ClaimedRoot.fileMessage(of: claim, path: source.file.name.path)
                let kept = observation.findings.filter { finding in
                    switch finding.identifier {
                    case "compound type name": !roots.contains(finding.location.position)
                    case "path name grammar": finding.message != message
                    default: true
                    }
                }
                return Lint.Rule.Observation(
                    findings: kept,
                    coverage: observation.coverage,
                    applicability: observation.applicability
                )
            },
            repair: repair
        )
    }
}

extension Naming {
    /// The root a package's name claims, where it is spelled as one word: a top-level type, and the first segment of
    /// a file name.
    internal enum ClaimedRoot {}
}

extension Naming.ClaimedRoot {
    /// Where the names of the top-level types that claim `claim` start, as `compound type name` places its findings.
    internal static func positions(
        of claim: Package.Concept,
        in source: borrowing Lint.Source.Parsed
    ) -> Swift::Set<Text.Location> {
        var positions: Swift::Set<Text.Location> = []
        for item in Lint.Syntax.Conditional.statements(source.tree.statements) {
            guard case .decl(let decl) = item.item, let token = name(of: decl),
                Package.Concept(type: [token.text.filter { $0 != "`" }]) == claim
            else { continue }
            let location = source.converter.location(for: token.positionAfterSkippingLeadingTrivia)
            let at = Source.Location(
                fileID: source.file.name.id,
                filePath: source.file.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            )
            positions.insert(at.position)
        }
        return positions
    }

    /// The message `path name grammar` gives when the first segment of the file at `path` is the claimed root, as
    /// itself or followed by words that are not run together (`DomainNameSystem Tests`); nil otherwise.
    internal static func fileMessage(of claim: Package.Concept, path: Swift::String) -> Swift::String? {
        guard let filename = path.split(separator: "/").last, filename.hasSuffix(".swift") else { return nil }
        let full = Swift::String(filename.dropLast(".swift".count))
        var basename = full
        if let plusIndex = basename.firstIndex(of: "+") {
            basename = Swift::String(basename[basename.startIndex..<plusIndex])
        }
        if let whereRange = basename.range(of: " where ") {
            basename = Swift::String(basename[basename.startIndex..<whereRange.lowerBound])
        }
        guard let segment = basename.split(separator: ".").first.map(Swift::String.init) else { return nil }
        let words = segment.split(separator: " ").map(Swift::String.init)
        guard let first = words.first, Package.Concept(type: [first]) == claim,
            !words.dropFirst().contains(where: { namingWordIsCompound($0, words: []) })
        else { return nil }
        return namingPathGrammarBasenameMessage(segment: segment, basename: full)
    }

    private static func name(of decl: DeclSyntax) -> TokenSyntax? {
        if let d = decl.as(StructDeclSyntax.self) { return d.name }
        if let d = decl.as(EnumDeclSyntax.self) { return d.name }
        if let d = decl.as(ClassDeclSyntax.self) { return d.name }
        if let d = decl.as(ActorDeclSyntax.self) { return d.name }
        if let d = decl.as(ProtocolDeclSyntax.self) { return d.name }
        return nil
    }
}
