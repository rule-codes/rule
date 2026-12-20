internal import Lint
internal import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension `Standard Type Path` {
    struct Scan {
        struct Finding {
            let anchor: Syntax
            let path: [Swift::String]
        }

        let expected: [Swift::String]
        private(set) var findings: [Finding] = []

        init(expected: [Swift::String]) {
            self.expected = expected
        }

        mutating func scan(_ tree: SourceFileSyntax) {
            scan(tree.statements.compactMap { $0.item.as(DeclSyntax.self) }, in: [])
        }

        private mutating func scan(_ declarations: [DeclSyntax], in parent: [Swift::String]) {
            for decl in declarations where findings.isEmpty {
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
                let declared: (path: [Swift::String], anchor: Syntax, members: MemberBlockSyntax)? =
                    if let node = decl.as(ExtensionDeclSyntax.self), let path = standardTypePathOf(node.extendedType) {
                        (parent + path, Syntax(node.extendedType), node.memberBlock)
                    } else if let node = decl.as(StructDeclSyntax.self) {
                        (parent + [node.name.text], Syntax(node.name), node.memberBlock)
                    } else if let node = decl.as(EnumDeclSyntax.self) {
                        (parent + [node.name.text], Syntax(node.name), node.memberBlock)
                    } else if let node = decl.as(ClassDeclSyntax.self) {
                        (parent + [node.name.text], Syntax(node.name), node.memberBlock)
                    } else if let node = decl.as(ActorDeclSyntax.self) {
                        (parent + [node.name.text], Syntax(node.name), node.memberBlock)
                    } else {
                        nil
                    }
                guard let declared else { continue }
                let path = declared.path.map { $0.filter { $0 != "`" } }
                if check(path, at: declared.anchor) {
                    scan(declared.members.members.map(\.decl), in: path)
                }
            }
        }

        private mutating func check(_ path: [Swift::String], at anchor: Syntax) -> Swift::Bool {
            let declared = path.map { $0.lowercased() }
            let wanted = expected.map { $0.lowercased() }
            guard declared.first == wanted.first else { return false }
            guard zip(declared, wanted).contains(where: { $0 != $1 }) else { return true }
            findings.append(Finding(anchor: anchor, path: path))
            return false
        }
    }
}
