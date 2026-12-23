public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `macro expansion short name` = Lint.Rule(
        id: "macro expansion short name",
        default: .warning,
        controls: [
            .init(
                id: "macro expansion short name unqualified extension target",
                source: """
                    struct ValueMacro: ExtensionMacro {
                        static func expansion() -> [ExtensionDeclSyntax] {
                            ["extension Value: Swift.Sendable {}"]
                        }
                    }
                    """,
                path: "Sources/Value Macros/ValueMacro.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "macro expansion short name fully qualified types",
                source: """
                    struct ValueMacro: ExtensionMacro {
                        static func expansion() -> [ExtensionDeclSyntax] {
                            ["extension Domain.Value: Swift.Sendable {}"]
                        }
                    }
                    """,
                path: "Sources/Value Macros/ValueMacro.swift",
                expectation: .clean
            ),
            .init(
                id: "macro expansion short name unqualified inherited type",
                source: """
                    struct ValueMacro: ExtensionMacro {
                        static func expansion() -> [ExtensionDeclSyntax] {
                            ["extension Domain.Value: Sendable {}"]
                        }
                    }
                    """,
                path: "Sources/Value Macros/ValueMacro.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "macro expansion short name interpolated module selector",
                source: """
                    struct FeatureMacro: MemberAttributeMacro {
                        static func expansion() -> [AttributeSyntax] {
                            ["@\\(raw: moduleName)::FeatureBuilder", "@Swift::MainActor"]
                        }
                    }
                    """,
                path: "Sources/Feature Macros/FeatureMacro.swift",
                expectation: .clean
            ),
            .init(
                id: "macro expansion short name diagnostic message",
                source: """
                    struct ViewMacro: PeerMacro {
                        static func expansion() throws -> [DeclSyntax] {
                            context.diagnose(Diagnostic(node: node, message: Note("@View needs a struct")))
                            if bad { throw MacroExpansionErrorMessage("@View requires a view struct.") }
                            return ["@View struct Peer {}"]
                        }
                    }
                    """,
                path: "Sources/Feature Macros/ViewMacro.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "macro expansion short name alias the expansion declares",
                source: """
                    struct KeyMacro: PeerMacro {
                        static func expansion() -> [DeclSyntax] {
                            let alias = "\\(access)typealias Value = \\(type)"
                            return ["\\(raw: alias)\\nstatic var testValue: Value { \\(raw: value) }"]
                        }
                    }
                    """,
                path: "Sources/Key Macros/KeyMacro.swift",
                expectation: .clean
            ),
            .init(
                id: "macro expansion short name non macro code",
                source: """
                    struct Builder {
                        static func expansion() -> Swift.String {
                            "extension Value: Swift.Sendable {}"
                        }
                    }
                    """,
                path: "Sources/Builder/Builder.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            var records: [Diagnostic.Record] = []
            Lint.Syntax.walk(in: source.tree) { node in
                guard let function = node.as(FunctionDeclSyntax.self),
                    let body = namingMacroExpansionShortNameBody(function)
                else { return .visitChildren }
                let finder = NamingMacroExpansionShortNameFinder(viewMode: .sourceAccurate)
                finder.walk(body)
                for finding in finder.matches {
                    records.append(
                        Lint.Scope.record(
                            at: finding.literal.openingQuote,
                            in: source,
                            severity: severity,
                            identifier: "macro expansion short name",
                            message: namingMacroExpansionShortNameMessage(finding.name)
                        )
                    )
                }
                return .skipChildren
            }
            return records
        }
    )
}

internal func namingMacroExpansionShortNameMessage(_ name: Swift::String) -> Swift::String {
    "[macro expansion short name]: macro-generated source refers to the type `\(name)` by a "
        + "short or unqualified name; spell the full type name."
}

private func namingMacroExpansionShortNameBody(_ node: FunctionDeclSyntax) -> CodeBlockSyntax? {
    guard node.name.text == "expansion",
        node.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }),
        namingMacroExpansionShortNameIsMacroImplementation(node)
    else { return nil }
    return node.body
}

private let namingMacroExpansionShortNameProtocols: Swift::Set<Swift::String> = [
    "AccessorMacro",
    "BodyMacro",
    "CodeItemMacro",
    "DeclarationMacro",
    "ExpressionMacro",
    "ExtensionMacro",
    "MemberAttributeMacro",
    "MemberMacro",
    "PeerMacro",
    "PreambleMacro",
]

private func namingMacroExpansionShortNameIsMacroImplementation(
    _ node: FunctionDeclSyntax
) -> Swift::Bool {
    var current = Syntax(node).parent
    while let candidate = current {
        if let declaration = candidate.as(StructDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(EnumDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(ClassDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(ActorDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(ExtensionDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        current = candidate.parent
    }
    return false
}

private func namingMacroExpansionShortNameHasMacroConformance(
    _ clause: InheritanceClauseSyntax?
) -> Swift::Bool {
    guard let clause else { return false }
    for inherited in clause.inheritedTypes {
        if let identifier = inherited.type.as(IdentifierTypeSyntax.self),
            namingMacroExpansionShortNameProtocols.contains(identifier.name.text)
        {
            return true
        }
        if let member = inherited.type.as(MemberTypeSyntax.self),
            namingMacroExpansionShortNameProtocols.contains(member.name.text)
        {
            return true
        }
    }
    return false
}
