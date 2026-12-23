#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unconditional unchecked sendable` = Lint.Rule(.`unconditional unchecked sendable`, suppression: .next) { source in
            ConcurrencyUnconditionalUncheckedSendable(in: source.tree, index: source.index).findings.map { finding in
                Lint.Rule.Site(at: finding.position, case: "unconstrained", ["holes": finding.holes])
            }
        }
    }

    internal struct ConcurrencyUnconditionalUncheckedSendable {
        struct Finding {
            let position: AbsolutePosition
            let holes: Swift::String
        }

        struct Declaration {
            let parameters: [Swift::String]
            let constrained: Swift::Set<Swift::String>
            let stored: [TypeSyntax]
        }

        let index: Lint.Source.Index
        private(set) var findings: [Finding] = []
        private var declarations: [Swift::String: Declaration] = [:]

        init(in tree: SourceFileSyntax, index: Lint.Source.Index) {
            self.index = index
            var pending: [(InheritedTypeSyntax, Swift::String, Swift::Set<Swift::String>)] = []
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(StructDeclSyntax.self) {
                    declare(node.name.text, node.genericParameterClause, node.genericWhereClause, node.memberBlock, node.inheritanceClause)
                } else if let node = node.as(ClassDeclSyntax.self) {
                    declare(node.name.text, node.genericParameterClause, node.genericWhereClause, node.memberBlock, node.inheritanceClause)
                } else if let node = node.as(EnumDeclSyntax.self) {
                    declare(node.name.text, node.genericParameterClause, node.genericWhereClause, node.memberBlock, node.inheritanceClause)
                } else if let node = node.as(ExtensionDeclSyntax.self),
                    let inherited = concurrencyUncheckedSendable(node.inheritanceClause),
                    let name = concurrencyLeafName(node.extendedType)
                {
                    pending.append((inherited, name, Self.constrained(node.genericWhereClause)))
                }
                return .visitChildren
            }
            for (inherited, name, constrained) in pending {
                guard let declaration = declarations[name] else { continue }
                check(declaration, extra: constrained, at: inherited)
            }
            findings.sort { $0.position < $1.position }
        }

        private mutating func declare(
            _ name: Swift::String,
            _ generics: GenericParameterClauseSyntax?,
            _ whereClause: GenericWhereClauseSyntax?,
            _ block: MemberBlockSyntax,
            _ inheritance: InheritanceClauseSyntax?
        ) {
            var constrained = Self.constrained(whereClause)
            let parameters: [Swift::String] =
                generics?.parameters.map { parameter -> Swift::String in
                    if let inherited = parameter.inheritedType, Self.mentionsSendable(inherited) {
                        constrained.insert(parameter.name.text)
                    }
                    return parameter.name.text
                } ?? []
            let declaration = Declaration(parameters: parameters, constrained: constrained, stored: Self.storedTypes(block))
            declarations[name] = declaration
            if let inherited = concurrencyUncheckedSendable(inheritance) {
                check(declaration, extra: [], at: inherited)
            }
        }

        private mutating func check(_ declaration: Declaration, extra: Swift::Set<Swift::String>, at inherited: InheritedTypeSyntax) {
            let constrained = declaration.constrained.union(extra)
            let names = declaration.stored.flatMap { type in
                type.tokens(viewMode: .sourceAccurate).map(\.text)
            }
            var holes = declaration.parameters.filter { !constrained.contains($0) && names.contains($0) }.map { "`\($0)`" }
            for type in declaration.stored {
                for name in concurrencyExistentialProtocols(in: type)
                where concurrencyDeclaresProtocol(name, index: index) && !concurrencyRefinesSendable(name, index: index) {
                    holes.append("`any \(name)`")
                }
            }
            guard !holes.isEmpty else { return }
            findings.append(Finding(position: inherited.positionAfterSkippingLeadingTrivia, holes: holes.joined(separator: ", ")))
        }

        private static func constrained(_ clause: GenericWhereClauseSyntax?) -> Swift::Set<Swift::String> {
            var names: Swift::Set<Swift::String> = []
            for requirement in clause?.requirements ?? [] {
                guard case .conformanceRequirement(let conformance) = requirement.requirement,
                    mentionsSendable(conformance.rightType),
                    let name = concurrencyLeafName(conformance.leftType)
                else { continue }
                names.insert(name)
            }
            return names
        }

        private static func mentionsSendable(_ type: TypeSyntax) -> Swift::Bool {
            type.tokens(viewMode: .sourceAccurate).contains { $0.text == "Sendable" }
        }

        private static func storedTypes(_ block: MemberBlockSyntax) -> [TypeSyntax] {
            block.members.flatMap { member -> [TypeSyntax] in
                if let cases = member.decl.as(EnumCaseDeclSyntax.self) {
                    return cases.elements.flatMap { element in element.parameterClause?.parameters.map(\.type) ?? [] }
                }
                guard let declaration = member.decl.as(VariableDeclSyntax.self),
                    !declaration.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) })
                else { return [] }
                return declaration.bindings.compactMap { binding in
                    if let accessors = binding.accessorBlock?.accessors {
                        guard case .accessors(let list) = accessors,
                            list.allSatisfy({ ["willSet", "didSet"].contains($0.accessorSpecifier.text) })
                        else { return nil }
                    }
                    return binding.typeAnnotation?.type
                }
            }
        }
    }
#endif
