internal import Lint
internal import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension `Standard Type Path` {
    final class Visitor: SyntaxVisitor {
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

}
