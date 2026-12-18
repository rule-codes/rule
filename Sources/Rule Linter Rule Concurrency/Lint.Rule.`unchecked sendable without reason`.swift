public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unchecked sendable without reason` = Lint.Rule(
        id: "unchecked sendable without reason",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "unchecked sendable without reason class",
                source: "final class Box: @unchecked Sendable { var x = 0 }",
                path: "Sources/Concurrency Consumer/Box.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unchecked sendable without reason extension",
                source: "extension Box: @unchecked Sendable {}",
                path: "Sources/Concurrency Consumer/Box.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unchecked sendable without reason checked",
                source: "final class Box: Sendable { let m = Mutex(0) }",
                path: "Sources/Concurrency Consumer/Box.swift",
                expectation: .clean
            ),
            .init(
                id: "unchecked sendable without reason stated",
                source: "// SAFETY: the lock owns every mutable field.\n@frozen\nfinal class Box: @unchecked Sendable { var x = 0 }",
                path: "Sources/Concurrency Consumer/Box.swift",
                expectation: .clean
            ),
            .init(
                id: "unchecked sendable without reason in tests",
                source: "final class Box: @unchecked Sendable { var x = 0 }",
                path: "Tests/Concurrency Consumer Tests/Box.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard concurrencyIsSourceFile(source.file.name.path) else { return [] }
            let visitor = ConcurrencyUncheckedSendableVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            let lines = concurrencyLines(source.tree)
            return visitor.conformances.compactMap { conformance in
                let line = source.converter.location(for: conformance.position).line
                guard !concurrencyStatesSafety(above: line, in: lines) else { return nil }
                return concurrencyRecord(
                    conformance.position,
                    in: source,
                    severity: severity,
                    identifier: "unchecked sendable without reason",
                    message: conformance.immutable
                        ? concurrencyUncheckedSendableImmutableMessage : concurrencyUncheckedSendableWithoutReasonMessage
                )
            }
        }
    )
}

internal let concurrencyUncheckedSendableWithoutReasonMessage: Swift::String =
    "[unchecked sendable without reason]: first remove `@unchecked` and see whether it compiles. If it does not, "
    + "state why the conformance is sound in a `// SAFETY:` comment directly above the declaration, naming the "
    + "invariant (a lock that owns every mutable field, immutability after init, a single-thread platform, an "
    + "atomic hand-off)."

internal let concurrencyUncheckedSendableImmutableMessage: Swift::String =
    "[unchecked sendable without reason]: every stored property of this type is a `let`, so it likely compiles as "
    + "plain `Sendable`: remove `@unchecked`. If it does not compile, state why the conformance is sound in a "
    + "`// SAFETY:` comment directly above the declaration, naming the invariant."

internal final class ConcurrencyUncheckedSendableVisitor: SyntaxVisitor {
    struct Conformance {
        let position: AbsolutePosition
        let immutable: Swift::Bool
    }

    var conformances: [Conformance] = []
    private var members: [Swift::String: (MemberBlockSyntax, Swift::Bool)] = [:]
    private var extensions: [(InheritedTypeSyntax, Swift::String)] = []

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node.name.text, node.memberBlock, eligible: true, node.inheritanceClause)
        return .visitChildren
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        let final = node.modifiers.contains { $0.name.tokenKind == .keyword(.final) }
        record(node.name.text, node.memberBlock, eligible: final, node.inheritanceClause)
        return .visitChildren
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node.name.text, node.memberBlock, eligible: false, node.inheritanceClause)
        return .visitChildren
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node.name.text, node.memberBlock, eligible: false, node.inheritanceClause)
        return .visitChildren
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        if let inherited = concurrencyUncheckedSendable(node.inheritanceClause) {
            let name = concurrencyLeafName(node.extendedType) ?? node.extendedType.trimmedDescription
            extensions.append((inherited, name))
        }
        return .visitChildren
    }

    override func visitPost(_ node: SourceFileSyntax) {
        for (inherited, name) in extensions {
            let immutable = members[name].map { block, eligible in eligible && Self.allLet(block) } ?? false
            conformances.append(Conformance(position: inherited.positionAfterSkippingLeadingTrivia, immutable: immutable))
        }
        conformances.sort { $0.position < $1.position }
    }

    private func record(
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
