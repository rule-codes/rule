public import Lint
internal import Package
public import Rule
internal import Rule_Definitions
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `capability before noun` = Lint.Rule.`capability before noun`(in: nil)

    public static func `capability before noun`(in repository: Rule::Rule.Repository.Coordinate?) -> Lint.Rule {
        let name = repository?.name ?? "swift-radix"
        let formatter = Package.Concept(Package.Name(_unchecked: name)) == Package.Concept(type: ["Formatter"])
        return Lint.Rule(.`capability before noun`(package: name, ownsFormatter: formatter), suppression: .both) { source in
            guard let target = Manifest.target(ofPath: source.file.name.id),
                !target.hasSuffix("Test Support"),
                !target.split(separator: " ").contains(where: { $0 == "Macro" || $0 == "Macros" })
            else { return nil }
            var scan = ArchitectureCapabilityBeforeNounScan(repository: repository, packageRoots: source.index.roots)
            scan.scan(source.tree)
            return scan.findings
        }
    }
}

private let architectureCapabilityCatalog: Swift::Set<Swift::String> = [
    "Formatter",
    "Parser",
    "Coder",
    "Encoder",
    "Decoder",
    "Serializer",
    "Renderer",
    "View",
    "Builder",
    "Store",
    "Client",
    "Cache",
]

private let architectureCapabilitySupportNames: Swift::Set<Swift::String> = [
    "Error",
    "Options",
    "Option",
    "Context",
    "State",
    "CodingKeys",
]

internal struct ArchitectureCapabilityBeforeNounScan {
    let repository: Rule::Rule.Repository.Coordinate?
    var ownedTopLevelTypes: Swift::Set<Swift::String> = []
    private(set) var findings: [Lint.Rule.Site] = []

    init(repository: Rule::Rule.Repository.Coordinate?, packageRoots: Swift::Set<Swift::String>) {
        self.repository = repository
        self.ownedTopLevelTypes = packageRoots
    }
}

extension ArchitectureCapabilityBeforeNounScan {

    mutating func scan(_ tree: SourceFileSyntax) {
        collectTopLevelTypes(tree.statements)
        scan(tree.statements, prefix: [])
    }

    private mutating func collectTopLevelTypes(_ statements: CodeBlockItemListSyntax) {
        for statement in statements {
            guard let decl = statement.item.as(DeclSyntax.self) else { continue }
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements {
                        collectTopLevelTypes(nested)
                    }
                }
                continue
            }
            if let name = nominalName(of: decl) {
                ownedTopLevelTypes.insert(name)
            }
        }
    }

    private mutating func scan(_ statements: CodeBlockItemListSyntax, prefix: [Swift::String]) {
        for statement in statements {
            guard let decl = statement.item.as(DeclSyntax.self) else { continue }
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements {
                        scan(nested, prefix: prefix)
                    }
                }
                continue
            }
            if let ext = decl.as(ExtensionDeclSyntax.self) {
                let segments = typeSegments(of: ext.extendedType)
                scanMembers(ext.memberBlock.members, prefix: prefix + segments)
                continue
            }
            if let member = nominalDecl(of: decl) {
                let path = prefix + [member.name]
                if member.isPublicOrPackage {
                    check(path: path, position: member.token.positionAfterSkippingLeadingTrivia)
                }
                scanMembers(member.members, prefix: path)
            }
        }
    }

    private mutating func scanMembers(_ members: MemberBlockItemListSyntax, prefix: [Swift::String]) {
        for item in members {
            let decl = item.decl
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .decls(let nested) = clause.elements {
                        scanMembers(nested, prefix: prefix)
                    }
                }
                continue
            }
            if let member = nominalDecl(of: decl) {
                let path = prefix + [member.name]
                if member.isPublicOrPackage {
                    check(path: path, position: member.token.positionAfterSkippingLeadingTrivia)
                }
                scanMembers(member.members, prefix: path)
            }
        }
    }

    private mutating func check(path: [Swift::String], position: AbsolutePosition) {
        guard path.count >= 2, let root = path.first, let leaf = path.last else { return }
        let full = path.joined(separator: ".")

        if architectureCapabilityCatalog.contains(leaf),
            path.dropLast().contains(where: { architectureCapabilityCatalog.contains($0) }),
            path.dropLast().last == leaf
        {
            findings.append(Lint.Rule.Site(at: position, case: "nested in itself", ["full": full, "leaf": leaf]))
            return
        }

        guard architectureCapabilityCatalog.contains(root),
            !architectureCapabilitySupportNames.contains(leaf),
            !ownedTopLevelTypes.contains(root)
        else { return }
        if let repository {
            let name = Package.Name(_unchecked: repository.name)
            let rootConcept = Package.Concept(type: [root])
            if Package.Concept(name) == rootConcept {
                return
            }
            if repository.kind == .atom, architecturePackageWords(of: name).first == rootConcept.text {
                return
            }
        }
        findings.append(
            Lint.Rule.Site(at: position, case: "under a capability root", ["full": full, "leaf": leaf, "root": root])
        )
    }

    private func typeSegments(of type: TypeSyntax) -> [Swift::String] {
        if let member = type.as(MemberTypeSyntax.self) {
            return typeSegments(of: member.baseType) + [unescaped(member.name.text)]
        }
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            return [unescaped(identifier.name.text)]
        }
        return []
    }

    private func unescaped(_ raw: Swift::String) -> Swift::String {
        raw.filter { $0 != "`" }
    }

    private func nominalName(of decl: DeclSyntax) -> Swift::String? {
        if let node = decl.as(StructDeclSyntax.self) { return unescaped(node.name.text) }
        if let node = decl.as(EnumDeclSyntax.self) { return unescaped(node.name.text) }
        if let node = decl.as(ClassDeclSyntax.self) { return unescaped(node.name.text) }
        if let node = decl.as(ActorDeclSyntax.self) { return unescaped(node.name.text) }
        return nil
    }

    private func nominalDecl(
        of decl: DeclSyntax
    ) -> (name: Swift::String, token: TokenSyntax, isPublicOrPackage: Swift::Bool, members: MemberBlockItemListSyntax)? {
        if let node = decl.as(StructDeclSyntax.self) {
            return (unescaped(node.name.text), node.name, isExposed(node.modifiers), node.memberBlock.members)
        }
        if let node = decl.as(EnumDeclSyntax.self) {
            return (unescaped(node.name.text), node.name, isExposed(node.modifiers), node.memberBlock.members)
        }
        if let node = decl.as(ClassDeclSyntax.self) {
            return (unescaped(node.name.text), node.name, isExposed(node.modifiers), node.memberBlock.members)
        }
        if let node = decl.as(ActorDeclSyntax.self) {
            return (unescaped(node.name.text), node.name, isExposed(node.modifiers), node.memberBlock.members)
        }
        return nil
    }

    private func isExposed(_ modifiers: DeclModifierListSyntax) -> Swift::Bool {
        modifiers.contains {
            $0.name.tokenKind == .keyword(.public)
                || $0.name.tokenKind == .keyword(.open)
                || $0.name.tokenKind == .keyword(.package)
        }
    }
}
