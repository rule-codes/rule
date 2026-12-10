public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `suite categories` = Lint.Rule(
        id: "suite categories",
        default: .warning,
        controls: [
            .init(
                id: "suite categories missing",
                source: "@Suite struct Example {}",
                path: "Sources/Framework Core/MissingCategories.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "suite categories canonical",
                source: "@Suite struct Example { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }",
                path: "Sources/Framework Core/CanonicalCategories.swift",
                expectation: .clean
            ),
            .init(
                id: "suite categories nested nominal",
                source: "enum Host { @Suite struct Example {} }",
                path: "Sources/Framework Core/NestedNominal.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            return Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: source.tree,
                where: { node in
                    suiteCategoriesHasSuiteAttribute(node.attributes)
                        && suiteCategoriesIsTopLevel(Syntax(node))
                }
            ).compactMap { node in
                let missing = suiteCategoriesMissingFromBody(node.memberBlock)
                guard !missing.isEmpty else { return nil }
                return source.record(
                    at: node.name.positionAfterSkippingLeadingTrivia,
                    severity: severity,
                    identifier: "suite categories",
                    message: frameworkSuiteCategoriesMessage + " Missing: \(missing.joined(separator: ", "))."
                )
            }
        },
        repair: { source in
            guard let contents = frameworkSuiteCategoriesFixed(source) else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: contents)])
        }
    )
}

@usableFromInline
internal let frameworkSuiteCategoriesMessage: Swift::String =
    "[suite categories] [TEST-005]: top-level `@Suite struct` MUST contain "
    + "all three canonical sub-suites declared via nested "
    + "`@Suite struct (Unit | \\`Edge Case\\` | Integration)`. "
    + "Fixed categories enable cross-package grep-ability per `[TEST-005]`. "
    + "Performance benchmarking is OUT of the test-framework scope — done "
    + "via separate benchmark packages per the `benchmark` skill. A "
    + "`Performance` sub-suite may still exist (rule won't fire on extras) "
    + "but is no longer required."

internal func suiteCategoriesHasSuiteAttribute(_ attrs: AttributeListSyntax) -> Swift::Bool {
    for attr in attrs {
        guard case .attribute(let a) = attr else { continue }
        let name = a.attributeName.trimmedDescription
        if name == "Suite" || name.hasSuffix(".Suite") {
            return true
        }
    }
    return false
}

internal func suiteCategoriesIsTopLevel(_ node: Syntax) -> Swift::Bool {
    var current = node.parent
    while let parent = current {
        if parent.is(ExtensionDeclSyntax.self) {
            current = parent.parent
            continue
        }
        if parent.is(StructDeclSyntax.self)
            || parent.is(EnumDeclSyntax.self)
            || parent.is(ClassDeclSyntax.self)
            || parent.is(ActorDeclSyntax.self)
        {
            return false
        }
        current = parent.parent
    }
    return true
}

private let suiteCategoriesCanonical: [Swift::String] = [
    "Unit", "`Edge Case`", "Integration",
]

internal func suiteCategoriesMissingFromBody(_ memberBlock: MemberBlockSyntax) -> [Swift::String] {
    var declared = Set<Swift::String>()
    for member in memberBlock.members {
        guard let structDecl = member.decl.as(StructDeclSyntax.self) else { continue }
        guard suiteCategoriesHasSuiteAttribute(structDecl.attributes) else { continue }
        let raw = structDecl.name.text
        let stripped = Lint.Syntax.Identifier.unescaped(raw)
        switch stripped {
        case "Unit": declared.insert("Unit")
        case "Edge Case": declared.insert("`Edge Case`")
        case "Integration": declared.insert("Integration")
        default: continue
        }
    }
    return suiteCategoriesCanonical.filter { !declared.contains($0) }
}
