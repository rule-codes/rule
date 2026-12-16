public import Lint
public import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `standard type path` = Lint.Rule.`standard type path`(in: nil, standing: .init())

    public static func `standard type path`(
        in repository: Rule::Rule.Repository.Coordinate?,
        standing: Rule::Rule.Repository.Standing
    ) -> Lint.Rule {
        let path = repository.flatMap { repository in
            standing.kind == Rule::Rule.Kind.standard.name
                ? standing.namespaces.map { StandardTypePath(package: repository.name, namespaces: $0) }
                : nil
        }
        return Lint.Rule(
            id: "standard type path",
            default: .warning,
            controls: standardTypePathControls(path),
            observe: { source, severity in
                guard let path, let target = Manifest.target(ofPath: source.file.name.path),
                    let expected = path.expected(target: target)
                else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let visitor = StandardTypePathVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter,
                    package: path.package,
                    expected: expected
                )
                visitor.walk(source.tree)
                return Lint.Rule.Observation(findings: visitor.matches, coverage: .measured)
            }
        )
    }
}

internal struct StandardTypePath: Swift.Sendable {
    let package: Swift::String
    let words: [Swift::String]
    let namespaces: Swift::Set<Swift::String>

    init(package: Swift::String, namespaces: Swift::Set<Swift::String>) {
        let name = package.lowercased()
        self.package = package
        self.words = (name.hasPrefix("swift-") ? Swift::String(name.dropFirst(6)) : name)
            .split(separator: "-")
            .map(Swift::String.init)
        self.namespaces = Swift::Set(namespaces.map { $0.lowercased() })
    }
}

private func standardTypePathSpelled(_ path: [Swift::String]) -> Swift::String {
    path.map { segment in
        segment.first.map { ("0"..."9").contains($0) } == true ? "`\(segment)`" : segment
    }
    .joined(separator: ".")
}

private func standardTypePathControls(_ path: StandardTypePath?) -> [Lint.Rule.Control] {
    let words = path?.words ?? ["iso", "9945"]
    let target = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    guard let path, let expected = path.expected(target: target) else {
        return [
            .init(
                id: "standard type path outside a standard",
                source: "extension Zebra.Quagga {}",
                path: "Sources/\(target)/Zebra.Quagga.swift",
                expectation: .clean,
                applicability: .inapplicable
            )
        ]
    }
    let spelled = standardTypePathSpelled(expected)
    var controls: [Lint.Rule.Control] = [
        .init(
            id: "standard type path follows the package name",
            source: "extension \(spelled) { public struct Zebra {} }",
            path: "Sources/\(target)/\(spelled.filter { $0 != "`" }).Zebra.swift",
            expectation: .clean
        )
    ]
    if expected.count > 1 {
        controls.append(
            .init(
                id: "standard type path nests where no repository is",
                source: "extension \(standardTypePathSpelled([expected[0]])) { public enum Quagga {} }",
                path: "Sources/\(target)/\(expected[0]).Quagga.swift",
                expectation: .findings(1)
            )
        )
    }
    return controls
}

private func standardTypePathOf(_ type: TypeSyntax) -> [Swift::String]? {
    var path: [Swift::String] = []
    var current: TypeSyntax? = type
    while let node = current {
        if let member = node.as(MemberTypeSyntax.self) {
            path.insert(member.name.text.filter { $0 != "`" }, at: 0)
            current = member.baseType
        } else if let identifier = node.as(IdentifierTypeSyntax.self) {
            path.insert(identifier.name.text.filter { $0 != "`" }, at: 0)
            current = nil
        } else {
            return nil
        }
    }
    return path
}

internal final class StandardTypePathVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let package: Swift::String
    let expected: [Swift::String]
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        package: Swift::String,
        expected: [Swift::String]
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.package = package
        self.expected = expected
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        scan(node.statements.compactMap { $0.item.as(DeclSyntax.self) }, in: [])
        return .skipChildren
    }

    private func scan(_ declarations: [DeclSyntax], in parent: [Swift::String]) {
        for decl in declarations where matches.isEmpty {
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements {
                        scan(nested.compactMap { $0.item.as(DeclSyntax.self) }, in: parent)
                    } else if case .decls(let members) = clause.elements {
                        scan(members.map(\.decl), in: parent)
                    }
                }
                continue
            }
            let declared: (path: [Swift::String], anchor: Syntax, members: MemberBlockSyntax)?
            if let node = decl.as(ExtensionDeclSyntax.self), let path = standardTypePathOf(node.extendedType) {
                declared = (parent + path, Syntax(node.extendedType), node.memberBlock)
            } else if let node = decl.as(StructDeclSyntax.self) {
                declared = (parent + [node.name.text], Syntax(node.name), node.memberBlock)
            } else if let node = decl.as(EnumDeclSyntax.self) {
                declared = (parent + [node.name.text], Syntax(node.name), node.memberBlock)
            } else if let node = decl.as(ClassDeclSyntax.self) {
                declared = (parent + [node.name.text], Syntax(node.name), node.memberBlock)
            } else if let node = decl.as(ActorDeclSyntax.self) {
                declared = (parent + [node.name.text], Syntax(node.name), node.memberBlock)
            } else {
                declared = nil
            }
            guard let declared else { continue }
            let path = declared.path.map { $0.filter { $0 != "`" } }
            if check(path, at: declared.anchor) {
                scan(declared.members.members.map(\.decl), in: path)
            }
        }
    }

    private func check(_ path: [Swift::String], at anchor: Syntax) -> Swift::Bool {
        let declared = path.map { $0.lowercased() }
        let wanted = expected.map { $0.lowercased() }
        guard declared.first == wanted.first else { return false }
        guard zip(declared, wanted).contains(where: { $0 != $1 }) else { return true }
        let location = converter.location(for: anchor.positionAfterSkippingLeadingTrivia)
        let spelled = standardTypePathSpelled(expected)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "standard type path",
                message: "[standard type path]: a standard's type path follows its package name. A word nests only "
                    + "where the words up to it name a repository of the fleet; the words after the last such point "
                    + "join into one name. `\(package)` declares `\(standardTypePathSpelled(path))`, but its path is "
                    + "`\(spelled)`; declare the standard's types under `\(spelled)`."
            )
        )
        return false
    }
}

extension StandardTypePath {

    func expected(target: Swift::String) -> [Swift::String]? {
        let spelled = target.split(whereSeparator: { $0 == " " || $0 == "-" }).map(Swift::String.init)
        guard spelled.map({ $0.lowercased() }) == words else { return nil }
        var segments: [Swift::String] = []
        var current = ""
        for (index, word) in spelled.enumerated() {
            current += word
            if index < spelled.count - 1, namespaces.contains(words.prefix(index + 1).joined(separator: "-")) {
                segments.append(current)
                current = ""
            }
        }
        segments.append(current)
        return segments
    }
}
