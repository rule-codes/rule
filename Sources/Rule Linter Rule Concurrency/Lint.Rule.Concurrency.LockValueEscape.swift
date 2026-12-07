public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A lock's body never returns the value it protects (rule-codes/issues#10). Swift 6.4.2 accepts a `withLock` body
    /// that returns the protected non-Sendable reference itself (swiftlang/swift#81274), and the caller then mutates it
    /// outside the lock. The rule fires only where the lock's value type is spelled, in the same file, as a class
    /// without `Sendable` or as `any` of a package protocol that does not refine `Sendable`.
    public static let `lock value escape` = Lint.Rule(
        id: "lock value escape",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "lock value escape shorthand",
                source: "final class Box { var n = 0 }\nfunc leak(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }",
                path: "Sources/Concurrency Consumer/Leak.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock value escape alias",
                source: "final class Box { var n = 0 }\nstruct S { let state = Mutex<Box>(Box())\n"
                    + "func leak() -> Box { state.withLock { s in let x = s; return x } } }",
                path: "Sources/Concurrency Consumer/Leak.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock value escape read",
                source: "final class Box { var n = 0 }\nfunc read(_ lock: borrowing Lock<Box>) -> Int { lock.withLock { $0.n } }",
                path: "Sources/Concurrency Consumer/Read.swift",
                expectation: .clean
            ),
            .init(
                id: "lock value escape swap",
                source: "final class Box { var n = 0 }\nfunc swap(_ lock: borrowing Lock<Box>) -> Box "
                    + "{ lock.withLock { s in let old = s; s = Box(); return old } }",
                path: "Sources/Concurrency Consumer/Swap.swift",
                expectation: .clean
            ),
            .init(
                id: "lock value escape sendable value",
                source: "final class Box: Sendable { let n = 0 }\nfunc get(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }",
                path: "Sources/Concurrency Consumer/Get.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let declarations = ConcurrencyLockDeclarationCollector(viewMode: .sourceAccurate)
            declarations.walk(source.tree)
            let visitor = ConcurrencyLockValueEscapeVisitor(
                locks: declarations.locks,
                classes: declarations.classes,
                index: source.index
            )
            visitor.walk(source.tree)
            return visitor.escapes.map { position in
                concurrencyRecord(
                    position,
                    in: source,
                    severity: severity,
                    identifier: "lock value escape",
                    message: concurrencyLockValueEscapeMessage
                )
            }
        }
    )
}

internal let concurrencyLockValueEscapeMessage: Swift::String =
    "[lock value escape]: this lock body returns the non-Sendable value the lock protects, so the caller uses it "
    + "outside the lock: a data race the compiler does not report (swiftlang/swift#81274). Return a value read from "
    + "it, or a fresh value; to take the value out, swap it (`let old = s; s = Box(); return old`)."

/// The lock declarations of a file, by name, with the value type each is spelled with, and the classes the file
/// declares, with whether each conforms to `Sendable` where it is declared.
internal final class ConcurrencyLockDeclarationCollector: SyntaxVisitor {
    var locks: [Swift::String: TypeSyntax] = [:]
    var classes: [Swift::String: Swift::Bool] = [:]

    private static let lockNames: Swift::Set<Swift::String> = ["Lock", "Mutex"]

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        let sendable =
            node.inheritanceClause?.inheritedTypes.contains { inherited in
                concurrencyLeafName(inherited.type) == "Sendable"
            } ?? false
        classes[node.name.text] = (classes[node.name.text] ?? false) || sendable
        return .visitChildren
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return .visitChildren }
        if let type = node.typeAnnotation?.type, let value = Self.value(of: type) {
            locks[name] = value
        } else if let call = node.initializer?.value.as(FunctionCallExprSyntax.self), let value = Self.value(of: call) {
            locks[name] = value
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        let name = (node.secondName ?? node.firstName).text
        if let value = Self.value(of: node.type) { locks[name] = value }
        return .visitChildren
    }

    private static func value(of type: TypeSyntax) -> TypeSyntax? {
        guard let leaf = concurrencyLeafName(type), lockNames.contains(leaf) else { return nil }
        return concurrencyGenericArguments(type).first
    }

    private static func value(of call: FunctionCallExprSyntax) -> TypeSyntax? {
        let callee = call.calledExpression
        let generic: GenericSpecializationExprSyntax? = callee.as(GenericSpecializationExprSyntax.self)
        let base = generic?.expression ?? callee
        let name =
            base.as(DeclReferenceExprSyntax.self)?.baseName.text
            ?? base.as(MemberAccessExprSyntax.self)?.declName.baseName.text
        guard let name, lockNames.contains(name) else { return nil }
        if let generic, let first = generic.genericArgumentClause.arguments.first, case .type(let type) = first.argument {
            return type
        }
        guard call.arguments.count == 1, let argument = call.arguments.first, argument.label == nil,
            let constructed = argument.expression.as(FunctionCallExprSyntax.self)?.calledExpression
                .as(DeclReferenceExprSyntax.self)
        else { return nil }
        return TypeSyntax(IdentifierTypeSyntax(name: .identifier(constructed.baseName.text)))
    }
}
