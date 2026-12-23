#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `xctest case` = Lint.Rule(.`xctest case`) { source in
            xctestCaseSites(source)
        }

        public static let `xctest case in fork` = Lint.Rule(.`xctest case`, suppression: .next) { source in
            xctestCaseSites(source)
        }
    }

    private func xctestCaseSites(_ source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        Lint.Syntax.collect(
            ClassDeclSyntax.self,
            in: source.tree,
            where: { $0.inheritanceClause?.inheritedTypes.contains { xctestCaseIsXCTestCase($0.type) } == true }
        ).map { Lint.Rule.Site($0.name) }
    }

    private func xctestCaseIsXCTestCase(_ type: TypeSyntax) -> Swift::Bool {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            return identifier.name.text == "XCTestCase"
        }
        guard let member = type.as(MemberTypeSyntax.self) else { return false }
        return member.name.text == "XCTestCase" && member.baseType.trimmedDescription == "XCTest"
    }
#endif
