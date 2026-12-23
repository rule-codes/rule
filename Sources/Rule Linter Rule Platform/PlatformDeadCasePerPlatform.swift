#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `dead case per platform` = Lint.Rule(.`dead case per platform`) { source in
            PlatformDeadCasePerPlatform.found(in: source.tree)
        }
    }

    internal let platformDeadCasePerPlatformPlatformPairs: [Swift::Set<Swift::String>] = [
        ["posix", "windows"],
        ["utf8", "utf16"],
        ["linux", "darwin"],
        ["linux", "darwin", "windows"],
        ["linux", "darwin", "windows", "freebsd"],
        ["macos", "linux"],
        ["macos", "windows"],
    ]

    internal func platformDeadCasePerPlatformMatchesPlatformPair(_ cases: [Swift::String]) -> Swift::Bool {
        let lower = Swift::Set(cases.map { $0.lowercased() })
        for pair in platformDeadCasePerPlatformPlatformPairs {
            if pair.isSubset(of: lower) {
                return true
            }
        }
        return false
    }

    internal func platformDeadCasePerPlatformIsStringVocabulary(_ node: EnumDeclSyntax) -> Swift::Bool {
        guard let rawType = node.inheritanceClause?.inheritedTypes.first?.type.trimmedDescription else {
            return false
        }
        return rawType == "String" || rawType == "Swift.String" || rawType == "Swift::String"
    }

    internal enum PlatformDeadCasePerPlatform {}

    extension PlatformDeadCasePerPlatform {
        internal static func found(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(EnumDeclSyntax.self) else { return .visitChildren }
                guard Lint.Visibility.isDeclared(minimum: .public, in: node.modifiers, orExtensionAround: Syntax(node)) else {
                    return .visitChildren
                }
                guard !platformDeadCasePerPlatformIsStringVocabulary(node) else {
                    return .visitChildren
                }
                var caseNames: [Swift::String] = []
                for member in Lint.Syntax.Conditional.members(node.memberBlock) {
                    guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else {
                        continue
                    }
                    for element in caseDecl.elements {
                        caseNames.append(element.name.text)
                    }
                }
                guard caseNames.count >= 2 else {
                    return .visitChildren
                }
                guard platformDeadCasePerPlatformMatchesPlatformPair(caseNames) else {
                    return .visitChildren
                }
                matches.append(Lint.Rule.Site(node.enumKeyword))
                return .visitChildren
            }
            return matches
        }
    }
#endif
