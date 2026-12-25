#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `xctest import` = Lint.Rule(.`xctest import`) { source in
            xctestImportSites(source) + xctestImportDisableSites(source)
        }

        public static let `xctest import in fork` = Lint.Rule(.`xctest import in fork`, suppression: .next) { source in
            xctestImportSites(source)
        }
    }

    private func xctestImportSites(_ source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        Lint.Syntax.collect(
            ImportDeclSyntax.self,
            in: source.tree,
            where: { xctestImportIsXCTestModule($0.path.trimmedDescription) }
        ).map { Lint.Rule.Site($0.path) }
    }

    private func xctestImportDisableSites(_ source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for token in source.tree.tokens(viewMode: .sourceAccurate) {
            for (trivia, start) in [
                (token.leadingTrivia, token.position),
                (token.trailingTrivia, token.endPositionBeforeTrailingTrivia),
            ] {
                var position = start
                for piece in trivia {
                    defer { position = position.advanced(by: piece.sourceLength.utf8Length) }
                    guard case .lineComment(let text) = piece, xctestImportDisablesSwiftLint(text) else { continue }
                    sites.append(Lint.Rule.Site(at: position, case: "SwiftLint disable"))
                }
            }
        }
        return sites
    }

    private func xctestImportDisablesSwiftLint(_ text: Swift::String) -> Swift::Bool {
        let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
        guard body.hasPrefix("swiftlint:disable") else { return false }
        let words = body.split(whereSeparator: { $0 == " " || $0 == "\t" })
        return words.dropFirst().contains { $0 == "no_xctest_import" }
    }

    private func xctestImportIsXCTestModule(_ pathText: Swift::String) -> Swift::Bool {
        let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
        return firstComponent == "XCTest"
    }

    extension Lint.Rule {
        public static let `suite categories` = Lint.Rule(
            .`suite categories`,
            repair: { source in
                guard let contents = frameworkSuiteCategoriesFixed(source) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            }
        ) { source in
            Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: source.tree,
                where: { node in
                    suiteCategoriesHasSuiteAttribute(node.attributes)
                        && suiteCategoriesIsTopLevel(Syntax(node))
                }
            ).compactMap { node -> Lint.Rule.Site? in
                let missing = suiteCategoriesMissingFromBody(node.memberBlock)
                guard !missing.isEmpty else { return nil }
                return Lint.Rule.Site(node.name, here: "Missing: \(missing.joined(separator: ", ")).")
            }
        }
    }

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
            if Lint.Scope.Declaration.nominal(parent) != nil { return false }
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
        public static let `xcuitest reference` = Lint.Rule(.`xcuitest reference`) { source in
            guard frameworkXCUITestIsUITestTarget(source.address) else { return [] }
            var sites: [Lint.Rule.Site] = []
            for node in Lint.Syntax.collect(
                ImportDeclSyntax.self,
                in: source.tree,
                where: { $0.path.trimmedDescription.split(separator: ".").first == "XCTest" }
            ) {
                sites.append(Lint.Rule.Site(node.path))
            }
            for token in source.tree.tokens(viewMode: .sourceAccurate) {
                guard case .identifier = token.tokenKind,
                    frameworkXCUITestNames.contains(token.text)
                else { continue }
                sites.append(Lint.Rule.Site(token))
            }
            return sites
        }
    }

    private let frameworkXCUITestNames: Swift::Set<Swift::String> = [
        "XCUIApplication", "XCUIElement", "XCUIElementQuery",
    ]

    private func frameworkXCUITestIsUITestTarget(_ file: Path::Path) -> Swift::Bool {
        let filePath = file.portable
        let components = filePath.split(whereSeparator: { $0 == "/" || $0 == "\\" })
        guard let tests = components.lastIndex(of: "Tests") else { return false }
        let target = components.index(after: tests)
        guard target < components.endIndex else { return false }
        return components[target].hasSuffix(" UI Tests")
    }
#endif
