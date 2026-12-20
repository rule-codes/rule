public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `hoisted error in public throws` = Lint.Rule(
        id: "hoisted error in public throws",
        default: .warning,
        controls: [
            .init(
                id: "hoisted error in public throws internal spelling",
                source: "public func read() throws(__ReadError) {}",
                path: "Sources/Throws Consumer/PublicHoistedError.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "hoisted error in public throws canonical spelling",
                source: "public func read() throws(Read.Error) {}",
                path: "Sources/Throws Consumer/PublicCanonicalError.swift",
                expectation: .clean
            ),
            .init(
                id: "hoisted error in public throws internal API",
                source: "func read() throws(__ReadError) {}",
                path: "Sources/Throws Consumer/InternalHoistedError.swift",
                expectation: .clean
            ),
            .init(
                id: "hoisted error in public throws do statement",
                source: "public func read() { do throws(__ReadError) { try load() } catch { } }",
                path: "Sources/Throws Consumer/DoHoistedError.swift",
                expectation: .clean
            ),
            .init(
                id: "hoisted error in public throws public initializer",
                source: "public struct R { public init() throws(__ReadError) {} }",
                path: "Sources/Throws Consumer/InitHoistedError.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(ThrowsClauseSyntax.self, in: source.tree)
                .compactMap(hoistedErrorType)
                .map { type in
                    Lint.Scope.record(
                        at: type,
                        in: source,
                        severity: severity,
                        identifier: "hoisted error in public throws",
                        message: throwsHoistedErrorMessage
                    )
                }
        }
    )
}

@usableFromInline
internal let throwsHoistedErrorMessage: Swift::String =
    "[hoisted error in public throws] [API-ERR-007]: typed-throws positions "
    + "MUST reference the canonical domain path, never a `__`-prefixed "
    + "hoisting workaround. Suppress the rule locally where an older "
    + "toolchain still makes the workaround strictly necessary."

private func hoistedLeafIdentifier(of type: TypeSyntax) -> Swift::String? {
    if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text }
    if let member = type.as(MemberTypeSyntax.self) { return member.name.text }
    return nil
}

private func isPublicDeclarationThrows(_ clause: ThrowsClauseSyntax) -> Bool {
    var node: Syntax? = clause.parent
    while let current = node {
        if current.is(DoStmtSyntax.self) || current.is(ClosureExprSyntax.self)
            || current.is(CodeBlockSyntax.self)
        {
            return false
        }
        let modifiers: DeclModifierListSyntax?
        if let decl = current.as(FunctionDeclSyntax.self) {
            modifiers = decl.modifiers
        } else if let decl = current.as(InitializerDeclSyntax.self) {
            modifiers = decl.modifiers
        } else if let decl = current.as(SubscriptDeclSyntax.self) {
            modifiers = decl.modifiers
        } else if let decl = current.as(VariableDeclSyntax.self) {
            modifiers = decl.modifiers
        } else {
            node = current.parent
            continue
        }
        let names = modifiers.map { $0.map(\.name.tokenKind) } ?? []
        if names.contains(.keyword(.public)) || names.contains(.keyword(.open)) { return true }
        let restricted: [TokenKind] = [
            .keyword(.internal), .keyword(.package), .keyword(.fileprivate), .keyword(.private),
        ]
        if names.contains(where: restricted.contains) { return false }
        var outer = current.parent
        while let enclosing = outer {
            if let ext = enclosing.as(ExtensionDeclSyntax.self) {
                return ext.modifiers.contains { $0.name.tokenKind == .keyword(.public) }
            }
            outer = enclosing.parent
        }
        return false
    }
    return false
}

private func hoistedErrorType(_ clause: ThrowsClauseSyntax) -> TypeSyntax? {
    guard let type = clause.type, isPublicDeclarationThrows(clause) else { return nil }
    guard let leaf = hoistedLeafIdentifier(of: type), leaf.hasPrefix("__") else { return nil }
    return type
}
