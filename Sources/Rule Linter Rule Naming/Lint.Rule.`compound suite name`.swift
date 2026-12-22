public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `compound suite name` = Lint.Rule(
        id: "compound suite name",
        default: .warning,
        controls: [
            .init(
                id: "compound suite name compound suite",
                source: "@Suite struct MemoryBufferTests {}",
                path: "Sources/Naming Core/CompoundSuite.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound suite name domain test",
                source: "extension MemoryBuffer { @Suite struct Test {} }",
                path: "Sources/Naming Core/LeafSuite.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name canonical categories in domain test",
                source: "extension Foo { @Suite struct Test { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {}; @Suite(.serialized) struct Performance {} } }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name category in test extension",
                source: "extension Foo.Test { @Suite struct Unit {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name noncanonical category in domain test",
                source: "extension Foo { @Suite struct Test { @Suite struct EdgeCase {} } }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound suite name category outside a domain test",
                source: "@Suite struct Unit {}\nextension Foo { @Suite struct Unit {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound suite name category reported once at a misplaced parent",
                source: "@Suite struct Test { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound suite name domain template",
                source: "extension Foo { @Suite struct `Foo Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} } }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name single-word fallback without a domain",
                source: "@Suite struct `Index Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }",
                path: "Tests/Naming Tests/Index Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name named test subdomain",
                source: "extension Parser { @Suite struct Parsing { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} } }\n"
                    + "extension Parser.Parsing { @Suite struct Unit {} }",
                path: "Tests/Naming Tests/Parser Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name noncanonical child of a named subdomain",
                source: "extension Parser { @Suite struct Parsing { @Suite struct Helpers {} } }",
                path: "Tests/Naming Tests/Parser Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound suite name concatenated tests suite in a domain",
                source: "extension Foo { @Suite struct FooTests {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound suite name noncanonical child of a misplaced parent",
                source: "@Suite struct `Foo Bar Tests` { @Suite struct Helpers {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "compound suite name categories in a Test namespace enum",
                source: "enum `Foo Tests` {}\nextension `Foo Tests` { enum Test { @Suite struct Unit {}; @Suite struct `Edge Case` {} } }\n"
                    + "extension Foo { enum Test { @Suite struct Integration {} } }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name categories in a Tests namespace extension",
                source: "extension `Foo Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name category in another plain namespace",
                source: "enum Helpers { @Suite struct Unit {} }",
                path: "Tests/Naming Tests/Foo Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound suite name top-level suite named like its file",
                source: "@Suite struct `Array where Element is Byte Tests` {}",
                path: "Tests/Naming Tests/Array where Element is Byte Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "compound suite name narrative suite",
                source: "@Suite struct `Memory Buffer Tests` {}",
                path: "Sources/Naming Core/NarrativeSuite.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let file = source.path.underlying.split(separator: "/").last?.dropLast(".swift".count).filter { $0 != "`" }
            return Lint.Syntax.collect(DeclSyntax.self, in: source.tree).compactMap { declaration in
                guard let name = compoundSuiteUnlawfulName(declaration) else { return nil }
                let isMember = declaration.parent?.is(MemberBlockItemSyntax.self) == true
                if !isMember, file?.hasSuffix(" Tests") == true, Lint.Syntax.Identifier.unescaped(name.text) == file { return nil }
                return Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "compound suite name",
                    message: namingCompoundSuiteMessage
                )
            }
        },
        repair: { source in namingCompoundSuiteRepair(source) }
    )
}

@usableFromInline
internal let namingCompoundSuiteMessage: Swift::String =
    "[compound suite name] [SWIFT-TEST-002]: a test suite is a subdomain of the source "
    + "type it covers, `extension Foo { @Suite struct <Subdomain> { ... } }`, holding "
    + "only the categories Unit, Edge Case, Integration and Performance, or the one top-level suite of its file, "
    + "named like the file: `@Suite struct \\`Foo Tests\\`` in `Foo Tests.swift`. No compound "
    + "`FooTests` name; a category sits only inside its suite. Where the extension "
    + "cannot compile (a generic host), a top-level single-word suite such as "
    + "`@Suite struct \\`Index Tests\\``."

private func compoundSuiteHasSuiteAttribute(_ attributes: AttributeListSyntax) -> Swift::Bool {
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self) else { continue }
        if attr.attributeName.trimmedDescription == "Suite" { return true }
    }
    return false
}

private let compoundSuiteCategories: Swift::Set<Swift::String> = [
    "Unit", "Edge Case", "Integration", "Performance",
]

private func compoundSuiteIsConcatenated(_ name: TokenSyntax) -> Swift::Bool {
    let unescaped = Lint.Syntax.Identifier.unescaped(name.text)
    return unescaped.hasSuffix("Tests") && !unescaped.hasSuffix(" Tests")
}

private func compoundSuiteIsSingleWordFallback(_ name: TokenSyntax) -> Swift::Bool {
    let unescaped = Lint.Syntax.Identifier.unescaped(name.text)
    guard name.text.hasPrefix("`"), unescaped.hasSuffix(" Tests") else { return false }
    let word = unescaped.dropLast(" Tests".count)
    guard let first = word.first else { return false }
    return first.isUppercase && !word.contains(" ")
}

private func compoundSuiteIsTestNamespace(_ container: Syntax) -> Swift::Bool {
    if let extensionDecl = container.as(ExtensionDeclSyntax.self) {
        let last =
            extensionDecl.extendedType.as(MemberTypeSyntax.self)?.name
            ?? extensionDecl.extendedType.as(IdentifierTypeSyntax.self)?.name
        guard let last else { return false }
        let unescaped = Lint.Syntax.Identifier.unescaped(last.text)
        return unescaped == "Test" || unescaped.hasSuffix(" Tests")
    }
    let name = container.as(EnumDeclSyntax.self)?.name ?? container.as(StructDeclSyntax.self)?.name
    guard let name else { return false }
    return Lint.Syntax.Identifier.unescaped(name.text) == "Test"
}

private func compoundSuiteIsLawful(_ node: Syntax, name: TokenSyntax) -> Swift::Bool {
    guard node.parent?.is(MemberBlockItemSyntax.self) == true,
        let container = node.parent?.parent?.parent?.parent
    else {
        return compoundSuiteIsSingleWordFallback(name)
    }
    let isCategory = compoundSuiteCategories.contains(Lint.Syntax.Identifier.unescaped(name.text))
    if isCategory, compoundSuiteIsTestNamespace(container) { return true }
    if !container.is(ExtensionDeclSyntax.self),
        let group = container.asProtocol((any DeclGroupSyntax).self),
        compoundSuiteHasSuiteAttribute(group.attributes)
    {
        return isCategory
    }
    if let extensionDecl = container.as(ExtensionDeclSyntax.self) {
        if isCategory { return extensionDecl.extendedType.is(MemberTypeSyntax.self) }
        return !compoundSuiteIsConcatenated(name)
    }
    guard
        container.is(StructDeclSyntax.self)
            || container.is(EnumDeclSyntax.self)
            || container.is(ClassDeclSyntax.self)
            || container.is(ActorDeclSyntax.self)
    else { return false }
    return !isCategory && !compoundSuiteIsConcatenated(name)
}

private func compoundSuiteUnlawfulName(_ declaration: DeclSyntax) -> TokenSyntax? {
    let suite: (attributes: AttributeListSyntax, name: TokenSyntax)? =
        if let node = declaration.as(StructDeclSyntax.self) {
            (node.attributes, node.name)
        } else if let node = declaration.as(ClassDeclSyntax.self) {
            (node.attributes, node.name)
        } else if let node = declaration.as(ActorDeclSyntax.self) {
            (node.attributes, node.name)
        } else if let node = declaration.as(EnumDeclSyntax.self) {
            (node.attributes, node.name)
        } else {
            nil
        }
    guard let suite, compoundSuiteHasSuiteAttribute(suite.attributes),
        !compoundSuiteIsLawful(Syntax(declaration), name: suite.name)
    else { return nil }
    return suite.name
}
