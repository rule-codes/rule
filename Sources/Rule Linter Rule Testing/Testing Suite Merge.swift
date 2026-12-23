#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal struct `Testing Suite Merge` {
        let outline: `Testing Outline`
        let dissolved: Swift::Set<[Swift::String]>
        var members: [MemberBlockItemSyntax] = []
        var attributes: [(names: [Swift::String], text: Swift::String)] = []
        var stateful: Swift::Set<[Swift::String]> = []
        var hosts: Swift::Set<[Swift::String]> = []

        init(of tree: SourceFileSyntax) {
            let outline = `Testing Outline`(of: tree)
            var declared: Swift::Set<[Swift::String]> = []
            Lint.Syntax.walk(in: tree) { node in
                if node.is(FunctionDeclSyntax.self) { return .skipChildren }
                if let type = `Testing Outline`.type(node) {
                    declared.insert(`Testing Outline`.names(of: node) + [Manifest.Test.plain(type.name.text)])
                }
                return .visitChildren
            }
            var dissolved: Swift::Set<[Swift::String]> = []
            for suite in outline.suites {
                for count in suite.names.indices {
                    let names = Swift::Array(suite.names.prefix(count + 1))
                    if declared.contains(names) { dissolved.insert(names) }
                }
            }
            self.outline = outline
            self.dissolved = dissolved
        }
    }

    extension `Testing Suite Merge` {
        mutating func takes(_ statement: CodeBlockItemSyntax) -> Swift::Bool? {
            guard let decl = statement.item.as(DeclSyntax.self) else { return false }
            if let function = decl.as(FunctionDeclSyntax.self) {
                guard testingHasAttribute(function.attributes, named: "Test") else { return false }
                return keep(MemberBlockItemSyntax(decl: decl), in: []) ? true : nil
            }
            if `Testing Outline`.type(Syntax(decl)) != nil {
                let names = names(of: decl)
                guard dissolved.contains(names) else { return false }
                return dissolve(decl, at: names) ? true : nil
            }
            guard let extended = decl.as(ExtensionDeclSyntax.self) else {
                return Lint.Syntax.contains(AttributeSyntax.self, in: decl, where: { Self.marks($0) }) ? nil : false
            }
            let names = TestingUntimedTestVisitor.components(extended.extendedType.trimmedDescription)
            let items = Swift::Array(extended.memberBlock.members)
            let inner = items.filter { dissolved.contains(names + [Self.name($0.decl)]) }
            guard dissolved.contains(names) || !inner.isEmpty else {
                return Lint.Syntax.contains(AttributeSyntax.self, in: decl, where: { Self.marks($0) }) ? nil : false
            }
            guard extended.attributes.isEmpty, extended.modifiers.isEmpty, extended.inheritanceClause == nil,
                extended.genericWhereClause == nil, !Self.isRemarked(decl)
            else { return nil }
            if !dissolved.contains(names) {
                guard inner.count == items.count else { return nil }
                hosts.insert(names)
            }
            return take(items, at: names) ? true : nil
        }

        private mutating func take(_ items: [MemberBlockItemSyntax], at names: [Swift::String]) -> Swift::Bool {
            for item in items {
                let inner = names + [Self.name(item.decl)]
                if dissolved.contains(inner), `Testing Outline`.type(Syntax(item.decl)) != nil {
                    guard dissolve(item.decl, at: inner) else { return false }
                } else {
                    guard keep(item, in: names) else { return false }
                }
            }
            return true
        }

        private mutating func dissolve(_ decl: DeclSyntax, at names: [Swift::String]) -> Swift::Bool {
            guard !Self.isRemarked(decl), let type = `Testing Outline`.type(Syntax(decl)) else { return false }
            let block: MemberBlockSyntax
            if let node = decl.as(StructDeclSyntax.self), node.genericParameterClause == nil, node.inheritanceClause == nil {
                block = node.memberBlock
            } else if let node = decl.as(EnumDeclSyntax.self), node.genericParameterClause == nil, node.inheritanceClause == nil {
                block = node.memberBlock
            } else {
                return false
            }
            let text = type.attributes.trimmedDescription
            if !text.isEmpty, text != "@Suite" { attributes.append((names, text)) }
            return take(Swift::Array(block.members), at: names)
        }

        private mutating func keep(_ item: MemberBlockItemSyntax, in names: [Swift::String]) -> Swift::Bool {
            if let condition = item.decl.as(IfConfigDeclSyntax.self) {
                guard !Lint.Syntax.contains(AttributeSyntax.self, in: condition, where: { Self.marks($0) }) else { return false }
            }
            if item.decl.is(EnumCaseDeclSyntax.self) { return false }
            if item.decl.is(InitializerDeclSyntax.self) || item.decl.is(DeinitializerDeclSyntax.self) { stateful.insert(names) }
            if let variable = item.decl.as(VariableDeclSyntax.self),
                !variable.modifiers.contains(where: { ["static", "class"].contains($0.name.text) }),
                variable.bindings.contains(where: { $0.accessorBlock == nil })
            {
                stateful.insert(names)
            }
            members.append(item)
            return true
        }

        private func names(of decl: DeclSyntax) -> [Swift::String] {
            `Testing Outline`.names(of: Syntax(decl)) + [Self.name(decl)]
        }
    }

    extension `Testing Suite Merge` {
        var suiteAttributes: Swift::String? {
            let governing = attributes.filter { attribute in
                outline.tests.contains { $0.names.starts(with: attribute.names) }
            }
            guard let first = governing.first else { return "@Suite" }
            guard governing.count == 1, outline.tests.allSatisfy({ $0.names.starts(with: first.names) }) else { return nil }
            let marked = first.text.contains("@Suite") || first.text.contains("@Testing.Suite")
            return marked ? first.text : first.text + "\n@Suite"
        }

        var isUnambiguous: Swift::Bool {
            let places = Swift::Set(outline.tests.map(\.names))
            guard stateful.isEmpty || places.count == 1 && stateful == places else { return false }
            let keys = members.flatMap { Self.keys(of: $0.decl) }
            return Swift::Set(keys).count == keys.count
        }

        private static func keys(of decl: DeclSyntax) -> [Swift::String] {
            if let function = decl.as(FunctionDeclSyntax.self) {
                let parameters = function.signature.parameterClause.parameters.map { parameter in
                    testingHasAttribute(function.attributes, named: "Test")
                        ? parameter.firstName.text : parameter.firstName.text + ":" + parameter.type.trimmedDescription
                }
                return [Manifest.Test.plain(function.name.text) + "(" + parameters.joined(separator: ",") + ")"]
            }
            if let variable = decl.as(VariableDeclSyntax.self) {
                return variable.bindings.map { Manifest.Test.plain($0.pattern.trimmedDescription) }
            }
            let name = name(decl)
            return name.isEmpty ? [] : [name]
        }

        private static func name(_ decl: DeclSyntax) -> Swift::String {
            guard !decl.is(FunctionDeclSyntax.self), let named = decl.asProtocol((any NamedDeclSyntax).self) else { return "" }
            return Manifest.Test.plain(named.name.text)
        }

        private static func marks(_ attribute: AttributeSyntax) -> Swift::Bool {
            ["Test", "Suite", "Testing.Test", "Testing.Suite"].contains(attribute.attributeName.trimmedDescription)
        }

        private static func isRemarked(_ decl: DeclSyntax) -> Swift::Bool {
            decl.leadingTrivia.contains { piece in
                switch piece {
                case .lineComment, .blockComment, .docLineComment, .docBlockComment: true
                default: false
                }
            }
        }
    }
#endif
