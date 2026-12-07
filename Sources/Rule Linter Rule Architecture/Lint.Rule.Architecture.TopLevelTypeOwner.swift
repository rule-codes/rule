public import Lint
internal import Package
internal import Rule_Linter_Rule_Manifest
public import Rule_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `top level type owner` = Lint.Rule.`top level type owner`(in: nil)

    public static func `top level type owner`(in repository: Rule_Model::Rule.Repository.Coordinate?) -> Lint.Rule {
        Lint.Rule(
            id: "top level type owner",
            default: .warning,
            controls: architectureTopLevelTypeOwnerControls(in: repository),
            observe: { source, severity in
                guard let repository, (repository.layer ?? .control) != .control,
                    let target = manifestSourceTarget(ofPath: source.file.name.path),
                    !target.hasSuffix("Test Support"),
                    !target.split(separator: " ").contains(where: { $0 == "Macro" || $0 == "Macros" })
                else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let visitor = ArchitectureTopLevelTypeOwnerVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter,
                    package: repository.name
                )
                visitor.walk(source.tree)
                return Lint.Rule.Observation(findings: visitor.matches, coverage: .measured)
            }
        )
    }
}

private func architectureTopLevelTypeOwnerControls(
    in repository: Rule_Model::Rule.Repository.Coordinate?
) -> [Lint.Rule.Control] {
    let name = repository?.name ?? "swift-package"
    let root = "/workspace/\(name)"
    let words = architectureClaimWords(of: Package.Name(_unchecked: name))
    let owner = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
    let target = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    guard let repository, (repository.layer ?? .control) != .control else {
        return [
            .init(
                id: "top level type owner outside the layers",
                source: "public enum \(owner) {}\npublic enum Zebra {}",
                path: "\(root)/Sources/\(target)/\(owner).swift",
                expectation: .clean,
                applicability: .inapplicable
            )
        ]
    }
    return [
        .init(
            id: "top level type owner second type",
            source: "public struct \(owner) {}\npublic struct Zebra {}",
            path: "\(root)/Sources/\(target)/\(owner).swift",
            expectation: .findings(1)
        ),
        .init(
            id: "top level type owner own type",
            source: "public enum \(owner) {}",
            path: "\(root)/Sources/\(target)/\(owner).swift",
            expectation: .clean
        ),
        .init(
            id: "top level type owner unrelated gerund protocol",
            source: "public protocol Zebraable {}",
            path: "\(root)/Sources/\(target)/Zebraable.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "top level type owner conditional declaration",
            source: "#if Algebra\npublic struct Zebra {}\n#endif",
            path: "\(root)/Sources/\(target)/Zebra.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "top level type owner typealias at another path",
            source: "public typealias Zebra = Swift::Int",
            path: "\(root)/Sources/\(target)/Zebra.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "top level type owner typealias of its own type",
            source: "public enum \(owner) {}\npublic typealias Zebra = \(owner)",
            path: "\(root)/Sources/\(target)/\(owner).swift",
            expectation: .clean
        ),
        .init(
            id: "top level type owner typealias of its own able protocol",
            source: "public enum \(owner) { public protocol `Protocol` {} }\n"
                + "public typealias \(owner)able = \(owner).`Protocol`",
            path: "\(root)/Sources/\(target)/\(owner).swift",
            expectation: .clean
        ),
        .init(
            id: "top level type owner typealias of its own protocol by another name",
            source: "public enum \(owner) { public protocol `Protocol` {} }\n"
                + "public typealias Zebraable = \(owner).`Protocol`",
            path: "\(root)/Sources/\(target)/\(owner).swift",
            expectation: .findings(1)
        ),
        .init(
            id: "top level type owner internal type",
            source: "struct Zebra {}",
            path: "\(root)/Sources/\(target)/Zebra.swift",
            expectation: .clean
        ),
        .init(
            id: "top level type owner test support target",
            source: "public struct Zebra {}",
            path: "\(root)/Sources/\(target) Test Support/Zebra.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
        .init(
            id: "top level type owner macro target",
            source: "public struct Zebra {}",
            path: "\(root)/Sources/\(target) Macro Core/Zebra.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
        .init(
            id: "top level type owner macro near miss",
            source: "public struct Zebra {}",
            path: "\(root)/Sources/\(target) Macroscopic/Zebra.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "top level type owner tests",
            source: "public struct Zebra {}",
            path: "\(root)/Tests/\(target) Tests/Zebra.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
        .init(
            id: "top level type owner bare filename",
            source: "public struct Zebra {}",
            path: "Zebra.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
    ]
}

private func architectureTopLevelTypeOwnerAllows(
    _ name: Swift::String,
    isProtocol: Swift::Bool,
    package: Swift::String
) -> Swift::Bool {
    let owner = manifestConcept(of: Package.Name(_unchecked: package))
    let key = Package.Concept(type: [name])
    if key == owner { return true }
    if let vendor = ManifestVendor(Package.Name(_unchecked: package)), vendor.isNamespace(name) { return true }
    guard isProtocol else { return false }
    for suffix in ["ing", "able"] where key.text.hasSuffix(suffix) {
        let stem = key.text.dropLast(suffix.count)
        if stem.count >= 3, owner.text.hasPrefix(stem) { return true }
    }
    return false
}

/// The names of `type` from the outermost in, without backticks: `Initialization.Protocol` for
/// ``Initialization.`Protocol` ``; `nil` when `type` is not a plain path of names.
private func architectureTopLevelTypeOwnerPath(of type: TypeSyntax) -> [Swift::String]? {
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

/// Whether `type`, the value of a typealias, is the package's own type: `typealias DNS = DomainNameSystem` in the
/// package named for `DomainNameSystem` re-exports its own path.
private func architectureTopLevelTypeOwnerReexportsOwnPath(
    _ type: TypeSyntax,
    package: Swift::String
) -> Swift::Bool {
    guard let path = architectureTopLevelTypeOwnerPath(of: type) else { return false }
    return Package.Concept(type: path) == manifestConcept(of: Package.Name(_unchecked: package))
}

/// Whether `type`, the value of a typealias, is the nested `Protocol` of the package's own type: a typealias of it
/// names a protocol, and is judged as the protocol it names (`typealias Initiable = Initialization.Protocol`).
private func architectureTopLevelTypeOwnerNamesOwnProtocol(
    _ type: TypeSyntax,
    package: Swift::String
) -> Swift::Bool {
    guard let path = architectureTopLevelTypeOwnerPath(of: type), path.count > 1, path.last == "Protocol" else {
        return false
    }
    return Package.Concept(type: Swift::Array(path.dropLast())) == manifestConcept(of: Package.Name(_unchecked: package))
}

internal final class ArchitectureTopLevelTypeOwnerVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let package: Swift::String
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        package: Swift::String
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.package = package
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        inspect(node.statements)
        return .skipChildren
    }

    private func inspect(_ statements: CodeBlockItemListSyntax) {
        for statement in statements {
            guard let decl = statement.item.as(DeclSyntax.self) else { continue }
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements {
                        inspect(nested)
                    }
                }
                continue
            }
            let declared: (name: TokenSyntax, modifiers: DeclModifierListSyntax, isProtocol: Swift::Bool)? =
                if let node = decl.as(StructDeclSyntax.self) {
                    (node.name, node.modifiers, false)
                } else if let node = decl.as(EnumDeclSyntax.self) {
                    (node.name, node.modifiers, false)
                } else if let node = decl.as(ClassDeclSyntax.self) {
                    (node.name, node.modifiers, false)
                } else if let node = decl.as(ActorDeclSyntax.self) {
                    (node.name, node.modifiers, false)
                } else if let node = decl.as(ProtocolDeclSyntax.self) {
                    (node.name, node.modifiers, true)
                } else if let node = decl.as(TypeAliasDeclSyntax.self),
                    !architectureTopLevelTypeOwnerReexportsOwnPath(node.initializer.value, package: package)
                {
                    (
                        node.name, node.modifiers,
                        architectureTopLevelTypeOwnerNamesOwnProtocol(node.initializer.value, package: package)
                    )
                } else {
                    nil
                }
            guard let declared,
                declared.modifiers.contains(where: {
                    $0.name.tokenKind == .keyword(.public) || $0.name.tokenKind == .keyword(.open)
                })
            else { continue }
            let name = declared.name.text.filter { $0 != "`" }
            guard !name.hasPrefix("_"),
                !architectureTopLevelTypeOwnerAllows(name, isProtocol: declared.isProtocol, package: package)
            else { continue }
            let location = converter.location(for: declared.name.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "top level type owner",
                    message: "[top level type owner] [ARCH-ONE-TYPE]: a public top-level type `X` is declared only "
                        + "in `swift-x`, and an authority's namespace only in the package named for the authority. "
                        + "`\(package)` declares the top-level type `\(name)`, "
                        + "which it is not named for, so a top-level `\(name)` belongs to its own repository and is "
                        + "declared nowhere else; nest it under the package's type, or move it out. `_`-prefixed "
                        + "declarations, a typealias of the package's own type, nested `Protocol`s and the type's "
                        + "gerund or `-able` protocol are allowed beside it."
                )
            )
        }
    }
}
