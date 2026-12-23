#if Command
    internal import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Fork.Closure {
        struct Surface {
            var files: [File] = []
            var declared: Swift.Set<Swift.String> = []
            var published: Swift.Set<Swift.String> = []
        }
    }

    extension Rule.Fork.Closure.Surface {
        init(_ sources: [Swift.String: Swift.String]) {
            let trees = sources.sorted { $0.key < $1.key }.map { Parser.parse(source: $0.value) }
            for tree in trees {
                for decl in Self.declarations(tree.statements) {
                    guard let name = Self.type(decl) else { continue }
                    declared.insert(name)
                    if Self.shows(decl, unmarked: false) { published.insert(name) }
                }
            }
            for tree in trees {
                var file = File()
                for decl in Self.declarations(tree.statements) {
                    if let imported = decl.as(ImportDeclSyntax.self), let module = imported.path.first?.name.text {
                        let access = Self.access(imported)
                        if access.rawValue >= file.imports[module, default: .hidden].rawValue { file.imports[module] = access }
                    } else {
                        read(decl, unmarked: false, into: &file.signatures)
                    }
                }
                files.append(file)
            }
        }

        func sign(of modules: Swift.Set<Swift.String>, names: Swift.Set<Swift.String>) -> Swift.String? {
            var open: Swift.String?
            var seen: Swift.Set<Swift.String> = []
            for file in files {
                for module in modules {
                    guard let access = file.imports[module] else { continue }
                    switch access {
                    case .exported: return "re-exports it"
                    case .open: open = "imports it publicly"
                    case .plain: seen.formUnion(file.signatures.intersection(names.subtracting(declared).union([module])))
                    case .hidden: break
                    }
                }
            }
            return open ?? seen.min().map { "has its \($0) in the public API" }
        }

        var exported: Swift.Set<Swift.String> {
            Swift.Set(files.flatMap { $0.imports.filter { $0.value == .exported }.keys })
        }
    }

    extension Rule.Fork.Closure.Surface {
        static func declarations(_ items: CodeBlockItemListSyntax) -> [DeclSyntax] {
            items.flatMap { item -> [DeclSyntax] in
                guard let decl = item.item.as(DeclSyntax.self) else { return [] }
                return branches(decl) ?? [decl]
            }
        }

        static func declarations(_ items: MemberBlockItemListSyntax) -> [DeclSyntax] {
            items.flatMap { branches($0.decl) ?? [$0.decl] }
        }

        private static func branches(_ decl: DeclSyntax) -> [DeclSyntax]? {
            guard let conditional = decl.as(IfConfigDeclSyntax.self) else { return nil }
            return conditional.clauses.flatMap { clause -> [DeclSyntax] in
                switch clause.elements {
                case .statements(let items):
                    declarations(items)

                case .decls(let items):
                    declarations(items)

                default:
                    []
                }
            }
        }

        static func type(_ decl: DeclSyntax) -> Swift.String? {
            switch decl.kind {
            case .structDecl, .classDecl, .enumDecl, .actorDecl, .protocolDecl, .typeAliasDecl, .macroDecl:
                decl.asProtocol((any NamedDeclSyntax).self).map { plain($0.name) }

            default:
                nil
            }
        }

        static func plain(_ token: TokenSyntax) -> Swift.String {
            token.text.replacing("`", with: "")
        }

        static func access(_ decl: ImportDeclSyntax) -> Access {
            let attributes = decl.attributes.map(\.trimmedDescription)
            if attributes.contains("@_exported") { return .exported }
            if attributes.contains("@_implementationOnly") { return .hidden }
            let words = decl.modifiers.map(\.name.text)
            if words.contains("public") { return .open }
            return words.contains { ["package", "internal", "fileprivate", "private"].contains($0) } ? .hidden : .plain
        }

        static func shows(_ decl: DeclSyntax, unmarked: Swift.Bool) -> Swift.Bool {
            if let attributed = decl.asProtocol((any WithAttributesSyntax).self),
                attributed.attributes.contains(where: { $0.trimmedDescription.hasPrefix("@_spi") })
            {
                return false
            }
            guard let modified = decl.asProtocol((any WithModifiersSyntax).self) else { return unmarked }
            let words = modified.modifiers.filter { $0.detail == nil }.map(\.name.text)
            if words.contains(where: { $0 == "public" || $0 == "open" }) { return true }
            return unmarked && !words.contains { ["package", "internal", "fileprivate", "private"].contains($0) }
        }
    }

    extension Rule.Fork.Closure.Surface {
        private func read(_ decl: DeclSyntax, unmarked: Swift.Bool, into names: inout Swift.Set<Swift.String>) {
            if let extended = decl.as(ExtensionDeclSyntax.self) {
                let root = extended.extendedType.trimmedDescription.prefix { $0 != "." && $0 != "<" }
                let own = Swift.String(root).replacing("`", with: "")
                guard !declared.contains(own) || published.contains(own) else { return }
                let members = Self.declarations(extended.memberBlock.members)
                let open = Self.shows(decl, unmarked: false)
                if extended.inheritanceClause != nil || members.contains(where: { Self.shows($0, unmarked: open) }) {
                    Self.collect(decl, into: &names)
                }
                for member in members { read(member, unmarked: open, into: &names) }
                return
            }
            guard Self.shows(decl, unmarked: unmarked) else { return }
            Self.collect(decl, into: &names)
            guard let group = decl.asProtocol((any DeclGroupSyntax).self) else { return }
            for member in Self.declarations(group.memberBlock.members) {
                read(member, unmarked: decl.is(ProtocolDeclSyntax.self) || member.is(EnumCaseDeclSyntax.self), into: &names)
            }
        }

        private static func collect(_ decl: DeclSyntax, into names: inout Swift.Set<Swift.String>) {
            guard let variable = decl.as(VariableDeclSyntax.self) else {
                for child in decl.children(viewMode: .sourceAccurate) { collect(child, into: &names) }
                return
            }
            collect(Syntax(variable.attributes), into: &names)
            for binding in variable.bindings {
                if let annotation = binding.typeAnnotation {
                    collect(Syntax(annotation), into: &names)
                } else if let initializer = binding.initializer {
                    collect(Syntax(initializer), into: &names)
                }
            }
        }

        private static func collect(_ node: Syntax, into names: inout Swift.Set<Swift.String>) {
            switch node.kind {
            case .memberBlock, .codeBlock, .accessorBlock, .closureExpr: return
            default: break
            }
            if let type = node.as(IdentifierTypeSyntax.self) { names.insert(plain(type.name)) }
            if let reference = node.as(DeclReferenceExprSyntax.self) { names.insert(plain(reference.baseName)) }
            for child in node.children(viewMode: .sourceAccurate) { collect(child, into: &names) }
        }
    }
#endif
