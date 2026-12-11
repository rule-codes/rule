internal import SwiftParser
internal import SwiftSyntax

extension Rule.Source.Measurement {
    /// This measurement without the `AvoidRetroactiveConformances` findings the fleet admits (rule-codes/rule#61): a
    /// retroactive conformance of a type to a protocol `P` is admitted when the same extension also conforms the type
    /// to a protocol the measured package declares and that refines `P`, directly or through other protocols of the
    /// package. html-render's `extension String: WHATWG.HTML.View, @retroactive Renderer.Document.View` is such a case.
    /// `text` reads a file of the package by the path the measurement names it by; a file it cannot read admits nothing.
    package func admittingRetroactiveRefinements(text: (Swift.String) -> Swift.String?) -> Self {
        guard case .findings(let findings) = verdict,
            findings.contains(where: { $0.diagnostic.identifier == "AvoidRetroactiveConformances" })
        else { return self }
        var trees: [Swift.String: SourceFileSyntax] = [:]
        func tree(_ path: Swift.String) -> SourceFileSyntax? {
            if let cached = trees[path] { return cached }
            guard let source = text(path) else { return nil }
            let parsed = Parser.parse(source: source)
            trees[path] = parsed
            return parsed
        }
        let protocols = SourceRetroactiveProtocols(viewMode: .sourceAccurate)
        for file in files { if let parsed = tree(file) { protocols.walk(parsed) } }

        let kept = findings.filter { finding in
            guard finding.diagnostic.identifier == "AvoidRetroactiveConformances",
                let file = finding.diagnostic.location.file.path, let parsed = tree(file)
            else { return true }
            let converter = SourceLocationConverter(fileName: file, tree: parsed)
            let line = Swift.Int(finding.diagnostic.location.line.underlying)
            let finder = SourceRetroactiveExtension(converter: converter, line: line)
            finder.walk(parsed)
            guard let found = finder.found else { return true }
            return !protocols.admits(found)
        }
        guard kept.count != findings.count else { return self }
        let reported = kept + suppressions
        return Self(
            engine: engine,
            subject: subject,
            activeRules: activeRules,
            applicableRules: applicableRules,
            files: files,
            observations: observations,
            suppressions: suppressions,
            repairs: repairs.filter { repair in
                reported.contains { $0.rule == repair.rule && $0.diagnostic.location.file.path == repair.file }
            },
            controls: controls,
            verdict: kept.isEmpty ? .clean : .findings(kept)
        )
    }
}

/// The protocols a package declares, by their dotted path, each with the protocols it inherits as written.
private final class SourceRetroactiveProtocols: SyntaxVisitor {
    var inherited: [Swift.String: [Swift.String]] = [:]
    private var scope: [Swift.String] = []

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        scope.append(node.extendedType.trimmedDescription)
        return .visitChildren
    }
    override func visitPost(_ node: ExtensionDeclSyntax) { scope.removeLast() }
    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        scope.append(node.name.text)
        return .visitChildren
    }
    override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        scope.append(node.name.text)
        return .visitChildren
    }
    override func visitPost(_ node: EnumDeclSyntax) { scope.removeLast() }
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        scope.append(node.name.text)
        return .visitChildren
    }
    override func visitPost(_ node: ClassDeclSyntax) { scope.removeLast() }

    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        let path = (scope + [node.name.text]).joined(separator: ".").filter { $0 != "`" }
        inherited[path] = (node.inheritanceClause?.inheritedTypes ?? []).map {
            $0.type.trimmedDescription.filter { $0 != "`" }
        }
        return .skipChildren
    }

    /// The package's protocol `name` names, matched by its whole path or by the path's trailing components.
    private func declared(_ name: Swift.String) -> Swift.String? {
        if inherited[name] != nil { return name }
        return inherited.keys.sorted().first { $0.hasSuffix("." + name) || name.hasSuffix("." + $0) }
    }

    private static func same(_ one: Swift.String, _ other: Swift.String) -> Swift.Bool {
        one == other || one.hasSuffix("." + other) || other.hasSuffix("." + one)
    }

    /// Whether the package's protocol `name` refines `target`, directly or through the package's other protocols.
    private func refines(_ name: Swift.String, _ target: Swift.String, seen: inout Swift.Set<Swift.String>) -> Swift.Bool {
        guard let path = declared(name), seen.insert(path).inserted else { return false }
        for parent in inherited[path] ?? [] {
            if Self.same(parent, target) || refines(parent, target, seen: &seen) { return true }
        }
        return false
    }

    /// Whether every retroactive conformance of `found` is refined by one of its own conformances to a protocol the
    /// package declares.
    func admits(_ found: (retroactive: [Swift.String], own: [Swift.String])) -> Swift.Bool {
        !found.retroactive.isEmpty
            && found.retroactive.allSatisfy { target in
                found.own.contains { name in
                    var seen: Swift.Set<Swift.String> = []
                    return refines(name, target, seen: &seen)
                }
            }
    }
}

/// The extension that spans `line`, its retroactive conformances and its other ones, each as written.
private final class SourceRetroactiveExtension: SyntaxVisitor {
    let converter: SourceLocationConverter
    let line: Swift.Int
    var found: (retroactive: [Swift.String], own: [Swift.String])?

    init(converter: SourceLocationConverter, line: Swift.Int) {
        self.converter = converter
        self.line = line
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        let start = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
        let end = converter.location(for: node.memberBlock.leftBrace.positionAfterSkippingLeadingTrivia).line
        guard (start...end).contains(line), let clause = node.inheritanceClause else { return .visitChildren }
        var retroactive: [Swift.String] = []
        var own: [Swift.String] = []
        for inherited in clause.inheritedTypes {
            if let attributed = inherited.type.as(AttributedTypeSyntax.self),
                attributed.attributes.contains(where: {
                    $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "retroactive"
                })
            {
                retroactive.append(attributed.baseType.trimmedDescription.filter { $0 != "`" })
            } else {
                own.append(inherited.type.trimmedDescription.filter { $0 != "`" })
            }
        }
        found = (retroactive, own)
        return .skipChildren
    }
}
