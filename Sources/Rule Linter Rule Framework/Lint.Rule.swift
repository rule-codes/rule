public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `xctest import` = Lint.Rule(
        id: "xctest import",
        default: .warning,
        controls: xctestImportControls + [
            .init(
                id: "xctest import SwiftLint disable",
                source: "// swiftlint:disable:next no_xctest_import\nlet value = 1\n",
                path: "Sources/Framework Core/SwiftLintDisable.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xctest import other SwiftLint disable",
                source: "// swiftlint:disable:next force_try\nlet value = 1\n",
                path: "Sources/Framework Core/OtherSwiftLintDisable.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            xctestImportRecords(source, severity) + xctestImportDisableRecords(source, severity)
        }
    )

    public static let `xctest import in fork` = Lint.Rule(
        id: Lint.Rule.`xctest import`.id,
        default: Lint.Rule.`xctest import`.severity.default,
        suppression: .next,
        controls: xctestImportControls,
        observe: Lint.Rule.measured { source, severity in
            xctestImportRecords(source, severity)
        }
    )
}

private let xctestImportControls: [Lint.Rule.Control] = [
    .init(
        id: "xctest import XCTest",
        source: "import XCTest",
        path: "Sources/Framework Core/XCTestImport.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "xctest import Testing",
        source: "import Testing",
        path: "Sources/Framework Core/TestingImport.swift",
        expectation: .clean
    ),
    .init(
        id: "xctest import XCTestHelpers",
        source: "import XCTestHelpers",
        path: "Sources/Framework Core/XCTestHelpersImport.swift",
        expectation: .clean
    ),
]

private func xctestImportRecords(_ source: borrowing Lint.Source.Parsed, _ severity: Diagnostic.Severity) -> [Diagnostic.Record] {
    Lint.Syntax.collect(
        ImportDeclSyntax.self,
        in: source.tree,
        where: { xctestImportIsXCTestModule($0.path.trimmedDescription) }
    ).map { node in
        source.record(
            at: node.path.positionAfterSkippingLeadingTrivia,
            severity: severity,
            identifier: "xctest import",
            message: xctestImportMessage
        )
    }
}

private func xctestImportDisableRecords(_ source: borrowing Lint.Source.Parsed, _ severity: Diagnostic.Severity) -> [Diagnostic.Record] {
    var records: [Diagnostic.Record] = []
    for token in source.tree.tokens(viewMode: .sourceAccurate) {
        for (trivia, start) in [
            (token.leadingTrivia, token.position),
            (token.trailingTrivia, token.endPositionBeforeTrailingTrivia),
        ] {
            var position = start
            for piece in trivia {
                defer { position = position.advanced(by: piece.sourceLength.utf8Length) }
                guard case .lineComment(let text) = piece, xctestImportDisablesSwiftLint(text) else { continue }
                records.append(
                    source.record(
                        at: position,
                        severity: severity,
                        identifier: "xctest import",
                        message: xctestImportDisableMessage
                    )
                )
            }
        }
    }
    return records
}

private func xctestImportDisablesSwiftLint(_ text: Swift::String) -> Swift::Bool {
    let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
    guard body.hasPrefix("swiftlint:disable") else { return false }
    let words = body.split(whereSeparator: { $0 == " " || $0 == "\t" })
    return words.dropFirst().contains { $0 == "no_xctest_import" }
}

@usableFromInline
internal let xctestImportMessage: Swift::String =
    "[xctest import] [TEST-001]: rule.codes tests MUST use Swift Testing, "
    + "not XCTest. Replace `import XCTest` + `XCTestCase` subclasses with "
    + "`import Testing` + `@Test` functions inside `@Suite struct Unit {}` "
    + "/ `@Suite struct \\`Edge Case\\` {}`. XCTest also pulls Foundation "
    + "transitively, violating `[ARCH-LAYER-007]`."

@usableFromInline
internal let xctestImportDisableMessage: Swift::String =
    "[xctest import] [TEST-001]: a `swiftlint:disable` of `no_xctest_import` silences "
    + "SwiftLint's counterpart of this rule, which only a repository of class fork may "
    + "suppress. Remove the directive and the XCTest import it covers."

private func xctestImportIsXCTestModule(_ pathText: Swift::String) -> Swift::Bool {
    let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
    return firstComponent == "XCTest"
}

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

extension Lint.Rule {
    public static let `xcuitest reference` = Lint.Rule(
        id: "xcuitest reference",
        default: .warning,
        controls: [
            .init(
                id: "xcuitest reference application",
                source: "let application = XCUIApplication()",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference lawful Swift Testing suite",
                source: "import Testing\n@Suite struct Launch { @Test func starts() {} }",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "xcuitest reference inside Swift Testing near miss",
                source: "import Testing\n@Test func starts() { _ = XCUIElement.self }",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference element query",
                source: "let query: XCUIElementQuery",
                path: "Tests/Example UI Tests/Query Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference XCTest import",
                source: "import XCTest",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference outside UI test target",
                source: "let application = XCUIApplication()",
                path: "Tests/Example Tests/Launch Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard frameworkXCUITestIsUITestTarget(source.file.name.path) else { return [] }
            var matches: [Diagnostic.Record] = []
            for node in Lint.Syntax.collect(
                ImportDeclSyntax.self,
                in: source.tree,
                where: { $0.path.trimmedDescription.split(separator: ".").first == "XCTest" }
            ) {
                matches.append(
                    source.record(
                        at: node.path.positionAfterSkippingLeadingTrivia,
                        severity: severity,
                        identifier: "xcuitest reference",
                        message: frameworkXCUITestMessage
                    )
                )
            }
            for token in source.tree.tokens(viewMode: .sourceAccurate) {
                guard case .identifier = token.tokenKind,
                    frameworkXCUITestNames.contains(token.text)
                else { continue }
                matches.append(
                    source.record(
                        at: token.positionAfterSkippingLeadingTrivia,
                        severity: severity,
                        identifier: "xcuitest reference",
                        message: frameworkXCUITestMessage
                    )
                )
            }
            return matches
        }
    )
}

@usableFromInline
internal let frameworkXCUITestMessage: Swift::String =
    "[xcuitest reference] [TEST-XCUITEST]: in a test target whose directory "
    + "name ends in ` UI Tests`, do not import `XCTest` or use an identifier "
    + "exactly equal to `XCUIApplication`, `XCUIElement`, or `XCUIElementQuery`; "
    + "UI tests use only Swift Testing's `@Test` and `@Suite`."

private let frameworkXCUITestNames: Swift::Set<Swift::String> = [
    "XCUIApplication", "XCUIElement", "XCUIElementQuery",
]

private func frameworkXCUITestIsUITestTarget(_ filePath: Swift::String) -> Swift::Bool {
    let components = filePath.split(whereSeparator: { $0 == "/" || $0 == "\\" })
    guard let tests = components.lastIndex(of: "Tests") else { return false }
    let target = components.index(after: tests)
    guard target < components.endIndex else { return false }
    return components[target].hasSuffix(" UI Tests")
}
