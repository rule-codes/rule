public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unchecked sendable without reason` = Lint.Rule(
        .`unchecked sendable without reason`,
        suppression: .next
    ) { source in
        guard concurrencyIsSourceFile(source.file.name.id) else { return [] }
        let unchecked = ConcurrencyUncheckedSendable(in: source.tree)
        let lines = concurrencyLines(source.tree)
        return unchecked.conformances.compactMap { conformance in
            let line = source.converter.location(for: conformance.position).line
            guard !concurrencyStatesSafety(above: line, in: lines) else { return nil }
            return Lint.Rule.Site(at: conformance.position, case: conformance.immutable ? "immutable" : "without reason")
        }
    }
}

internal struct ConcurrencyUncheckedSendable {
    struct Conformance {
        let position: AbsolutePosition
        let immutable: Swift::Bool
    }

    private(set) var conformances: [Conformance] = []
    private var members: [Swift::String: (MemberBlockSyntax, Swift::Bool)] = [:]

    init(in tree: SourceFileSyntax) {
        var extensions: [(InheritedTypeSyntax, Swift::String)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let node = node.as(StructDeclSyntax.self) {
                record(node.name.text, node.memberBlock, eligible: true, node.inheritanceClause)
            } else if let node = node.as(ClassDeclSyntax.self) {
                let final = node.modifiers.contains { $0.name.tokenKind == .keyword(.final) }
                record(node.name.text, node.memberBlock, eligible: final, node.inheritanceClause)
            } else if let node = node.as(EnumDeclSyntax.self) {
                record(node.name.text, node.memberBlock, eligible: false, node.inheritanceClause)
            } else if let node = node.as(ActorDeclSyntax.self) {
                record(node.name.text, node.memberBlock, eligible: false, node.inheritanceClause)
            } else if let node = node.as(ExtensionDeclSyntax.self),
                let inherited = concurrencyUncheckedSendable(node.inheritanceClause)
            {
                let name = concurrencyLeafName(node.extendedType) ?? node.extendedType.trimmedDescription
                extensions.append((inherited, name))
            }
            return .visitChildren
        }
        for (inherited, name) in extensions {
            let immutable = members[name].map { block, eligible in eligible && Self.allLet(block) } ?? false
            conformances.append(Conformance(position: inherited.positionAfterSkippingLeadingTrivia, immutable: immutable))
        }
        conformances.sort { $0.position < $1.position }
    }

    private mutating func record(
        _ name: Swift::String,
        _ block: MemberBlockSyntax,
        eligible: Swift::Bool,
        _ clause: InheritanceClauseSyntax?
    ) {
        members[name] = (block, eligible)
        guard let inherited = concurrencyUncheckedSendable(clause) else { return }
        conformances.append(
            Conformance(position: inherited.positionAfterSkippingLeadingTrivia, immutable: eligible && Self.allLet(block))
        )
    }

    private static func allLet(_ block: MemberBlockSyntax) -> Swift::Bool {
        block.members.allSatisfy { member in
            guard let declaration = member.decl.as(VariableDeclSyntax.self),
                !declaration.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) })
            else { return true }
            guard declaration.bindingSpecifier.tokenKind == .keyword(.var) else { return true }
            return declaration.bindings.allSatisfy { binding in
                guard let accessors = binding.accessorBlock?.accessors else { return false }
                if case .accessors(let list) = accessors {
                    return !list.contains { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
                }
                return true
            }
        }
    }
}
