#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Package
    public import Rule
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `top level type owner` = Lint.Rule.`top level type owner`(in: nil)

        public static func `top level type owner`(in repository: Rule::Rule.Repository.Coordinate?) -> Lint.Rule {
            let name = repository?.name ?? "swift-package"
            let words = architectureClaimWords(of: Package.Name(_unchecked: name))
            let owner = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
            let spaced = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
            let layered = repository.map { ($0.kind ?? .control) != .control } ?? false
            return Lint.Rule(.`top level type owner`(package: name, owner: owner, target: spaced, layered: layered)) { source in
                guard let repository, (repository.kind ?? .control) != .control,
                    let target = Manifest.target(ofPath: source.address),
                    !target.hasSuffix("Test Support"),
                    !target.split(separator: " ").contains(where: { $0 == "Macro" || $0 == "Macros" })
                else { return nil }
                let package = repository.name
                return architectureTopLevelTypeOwnerNames(in: source.tree.statements, package: package).map { declared in
                    Lint.Rule.Site(declared.token, case: "not named for the package", ["package": package, "name": declared.name])
                }
            }
        }
    }

    private func architectureTopLevelTypeOwnerAllows(
        _ name: Swift::String,
        isProtocol: Swift::Bool,
        package: Swift::String
    ) -> Swift::Bool {
        let owners = Manifest.concepts(of: Package.Name(_unchecked: package))
        let key = Package.Concept(type: [name])
        if owners.contains(key) { return true }
        if ManifestVendor.isNamespace(name, of: Package.Name(_unchecked: package)) { return true }
        guard isProtocol else { return false }
        for suffix in ["ing", "able"] where key.text.hasSuffix(suffix) {
            let stem = key.text.dropLast(suffix.count)
            if owners.contains(where: { $0.text == stem || (stem.count >= 3 && $0.text.hasPrefix(stem)) }) { return true }
        }
        return false
    }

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

    private func architectureTopLevelTypeOwnerReexportsOwnPath(
        _ type: TypeSyntax,
        package: Swift::String
    ) -> Swift::Bool {
        guard let path = architectureTopLevelTypeOwnerPath(of: type) else { return false }
        return Manifest.concepts(of: Package.Name(_unchecked: package)).contains(Package.Concept(type: path))
    }

    private func architectureTopLevelTypeOwnerNamesOwnProtocol(
        _ type: TypeSyntax,
        package: Swift::String
    ) -> Swift::Bool {
        guard let path = architectureTopLevelTypeOwnerPath(of: type), path.count > 1, path.last == "Protocol" else {
            return false
        }
        return Manifest.concepts(of: Package.Name(_unchecked: package)).contains(Package.Concept(type: Swift::Array(path.dropLast())))
    }

    private func architectureTopLevelTypeOwnerNames(
        in statements: CodeBlockItemListSyntax,
        package: Swift::String
    ) -> [(token: TokenSyntax, name: Swift::String)] {
        var found: [(token: TokenSyntax, name: Swift::String)] = []
        for statement in statements {
            guard let decl = statement.item.as(DeclSyntax.self) else { continue }
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements {
                        found += architectureTopLevelTypeOwnerNames(in: nested, package: package)
                    }
                }
                continue
            }
            let declared: (name: TokenSyntax, modifiers: DeclModifierListSyntax, isProtocol: Swift::Bool)? =
                if let node = Lint.Scope.Declaration.type(decl) {
                    (node.name, node.modifiers, node.is(ProtocolDeclSyntax.self))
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
            found.append((declared.name, name))
        }
        return found
    }
#endif
