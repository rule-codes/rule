public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unsafe pointer in public signature` = Lint.Rule(
        id: "unsafe pointer in public signature",
        default: .error,
        suppression: .next,
        controls: [
            .init(
                id: "unsafe pointer in public signature closure parameter",
                source: "extension Buffer {\n    public func withBytes<R>(_ body: (UnsafeRawBufferPointer) -> R) -> R { fatalError() }\n}",
                path: "Sources/Memory Core/Buffer.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unsafe pointer in public signature property and initializer",
                source: "public struct Buffer {\n    public init(start: UnsafeMutablePointer<UInt8>) {}\n"
                    + "    public var base: Swift.UnsafeRawPointer? { nil }\n}",
                path: "Sources/Memory Core/Buffer.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "unsafe pointer in public signature span",
                source: "public struct Buffer {\n    public var bytes: RawSpan { fatalError() }\n"
                    + "    func withBytes<R>(_ body: (UnsafeRawBufferPointer) -> R) -> R { fatalError() }\n"
                    + "    private let base: UnsafeRawPointer\n}",
                path: "Sources/Memory Core/Buffer.swift",
                expectation: .clean
            ),
            .init(
                id: "unsafe pointer in public signature body",
                source: "public func sum(_ values: [Int]) -> Int {\n"
                    + "    values.withUnsafeBufferPointer { (pointer: UnsafeBufferPointer<Int>) in pointer.reduce(0, +) }\n}",
                path: "Sources/Memory Core/Sum.swift",
                expectation: .clean
            ),
            .init(
                id: "unsafe pointer in public signature declared contract",
                source: "public enum Kernel {\n    @unsafe public static func read(_ buffer: UnsafeMutableRawPointer) {}\n"
                    + "    @_spi(Syscall) public static func open(_ path: UnsafePointer<CChar>) {}\n}\n"
                    + "extension UnsafeRawPointer {\n    public func advanced(by size: Size) -> UnsafeRawPointer { self }\n}",
                path: "Sources/Kernel Core/Kernel.swift",
                expectation: .clean
            ),
            .init(
                id: "unsafe pointer in public signature test",
                source: "public func fixture(_ pointer: UnsafeRawPointer) {}",
                path: "Tests/Memory Core Tests/Fixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else { return [] }
            return MemoryUnsafePointerInPublicSignatureVisitor.found(in: source.tree).map { position in
                let location = source.converter.location(for: position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "unsafe pointer in public signature",
                    message: memoryUnsafePointerInPublicSignatureMessage
                )
            }
        }
    )
}

@usableFromInline
internal let memoryUnsafePointerInPublicSignatureMessage: Swift::String =
    "[unsafe pointer in public signature]: a public declaration names no `Unsafe…Pointer` in its "
    + "signature, closures it takes included. Give a `Span`, `MutableSpan`, `RawSpan` or `MutableRawSpan` "
    + "instead. Where a pointer is the point of the declaration, mark it `@unsafe`: the caller then states "
    + "`unsafe` at each use. Not reported: `@unsafe` and `@_spi` declarations and the members of an "
    + "extension of an `Unsafe…Pointer` type."

internal func memoryNamesUnsafePointer(_ node: some SyntaxProtocol) -> Swift::Bool {
    for token in node.tokens(viewMode: .sourceAccurate) {
        guard case .identifier(let name) = token.tokenKind else { continue }
        if name.hasPrefix("Unsafe"), name.hasSuffix("Pointer") { return true }
    }
    return false
}

internal func memoryAccess(_ modifiers: DeclModifierListSyntax) -> Swift::String? {
    for modifier in modifiers where modifier.detail == nil {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open): return "public"
        case .keyword(.package), .keyword(.internal), .keyword(.fileprivate), .keyword(.private): return "hidden"
        default: continue
        }
    }
    return nil
}

internal func memoryIsEffectivelyPublic(_ node: Syntax, modifiers: DeclModifierListSyntax) -> Swift::Bool {
    let own = memoryAccess(modifiers)
    if own == "hidden" { return false }
    var current = node.parent
    while let candidate = current {
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            return own == "public" || memoryAccess(extensionDecl.modifiers) == "public"
        }
        if let decl = candidate.asProtocol((any DeclGroupSyntax).self) {
            if candidate.is(ProtocolDeclSyntax.self) {
                return memoryIsEffectivelyPublic(candidate, modifiers: decl.modifiers)
            }
            guard own == "public" else { return false }
            return memoryIsEffectivelyPublic(candidate, modifiers: decl.modifiers)
        }
        if candidate.is(FunctionDeclSyntax.self) || candidate.is(ClosureExprSyntax.self)
            || candidate.is(AccessorBlockSyntax.self) || candidate.is(CodeBlockSyntax.self)
        {
            return false
        }
        current = candidate.parent
    }
    return own == "public"
}

internal func memoryAttributes(of node: Syntax) -> AttributeListSyntax? {
    if let decl = node.asProtocol((any WithAttributesSyntax).self) { return decl.attributes }
    return nil
}

internal func memoryDeclaresPointerContract(_ node: Syntax) -> Swift::Bool {
    var current: Syntax? = node
    while let candidate = current {
        if let attributes = memoryAttributes(of: candidate) {
            for element in attributes {
                guard let attribute = element.as(AttributeSyntax.self) else { continue }
                let name = attribute.attributeName.trimmedDescription
                if name == "unsafe" || name == "_spi" { return true }
            }
        }
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            let extended = extensionDecl.extendedType.trimmedDescription
            let leaf = extended.split(separator: ".").last.map(Swift::String.init) ?? extended
            let base = leaf.split(separator: "<").first.map(Swift::String.init) ?? leaf
            if base.hasPrefix("Unsafe"), base.hasSuffix("Pointer") { return true }
        }
        current = candidate.parent
    }
    return false
}

internal enum MemoryUnsafePointerInPublicSignatureVisitor {
}

extension MemoryUnsafePointerInPublicSignatureVisitor {

    static func found(in tree: some SyntaxProtocol) -> [AbsolutePosition] {
        var found: [AbsolutePosition] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let position = flagged(node) else {
                return isDeclaration(node) ? .skipChildren : .visitChildren
            }
            found.append(position)
            return .skipChildren
        }
        return found
    }

    private static func isDeclaration(_ node: Syntax) -> Swift::Bool {
        node.is(FunctionDeclSyntax.self) || node.is(InitializerDeclSyntax.self)
            || node.is(SubscriptDeclSyntax.self) || node.is(VariableDeclSyntax.self)
            || node.is(TypeAliasDeclSyntax.self) || node.is(EnumCaseDeclSyntax.self)
    }

    private static func flagged(_ node: Syntax) -> AbsolutePosition? {
        if let function = node.as(FunctionDeclSyntax.self) {
            return check(node, modifiers: function.modifiers, signature: [Syntax(function.signature)], at: function.name)
        }
        if let initializer = node.as(InitializerDeclSyntax.self) {
            return check(
                node,
                modifiers: initializer.modifiers,
                signature: [Syntax(initializer.signature)],
                at: initializer.initKeyword
            )
        }
        if let subscriptDecl = node.as(SubscriptDeclSyntax.self) {
            return check(
                node,
                modifiers: subscriptDecl.modifiers,
                signature: [Syntax(subscriptDecl.parameterClause), Syntax(subscriptDecl.returnClause)],
                at: subscriptDecl.subscriptKeyword
            )
        }
        if let variable = node.as(VariableDeclSyntax.self) {
            let types = variable.bindings.compactMap { $0.typeAnnotation.map(Syntax.init) }
            return check(node, modifiers: variable.modifiers, signature: types, at: variable.bindingSpecifier)
        }
        if let alias = node.as(TypeAliasDeclSyntax.self) {
            return check(node, modifiers: alias.modifiers, signature: [Syntax(alias.initializer)], at: alias.name)
        }
        if let enumCase = node.as(EnumCaseDeclSyntax.self) {
            guard let enumDecl = enumCase.parent?.parent?.parent?.parent?.as(EnumDeclSyntax.self),
                memoryIsEffectivelyPublic(Syntax(enumDecl), modifiers: enumDecl.modifiers),
                !memoryDeclaresPointerContract(node),
                memoryNamesUnsafePointer(enumCase)
            else { return nil }
            return enumCase.caseKeyword.positionAfterSkippingLeadingTrivia
        }
        return nil
    }

    private static func check(
        _ node: Syntax,
        modifiers: DeclModifierListSyntax,
        signature: [Syntax],
        at token: TokenSyntax
    ) -> AbsolutePosition? {
        guard memoryIsEffectivelyPublic(node, modifiers: modifiers),
            !memoryDeclaresPointerContract(node),
            signature.contains(where: { memoryNamesUnsafePointer($0) })
        else { return nil }
        return token.positionAfterSkippingLeadingTrivia
    }
}
