#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `macro expansion short name`: Self {
            Self(
                "macro expansion short name",
                statement: "macro-generated source spells the full type name.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "short name",
                        "macro-generated source refers to the type `‹name›` by a short or unqualified name; spell the full type name."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the string literals in the static `expansion` function of a macro implementation, parsed as source; "
                        + "diagnostic messages and other code are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "unqualified extension target",
                        at: "Sources/Value Macros/ValueMacro.swift",
                        """
                        struct ValueMacro: ExtensionMacro {
                            static func expansion() -> [ExtensionDeclSyntax] {
                                ["extension Value: Swift.Sendable {}"]
                            }
                        }
                        """
                    ),
                    .passes(
                        "fully qualified types",
                        at: "Sources/Value Macros/ValueMacro.swift",
                        """
                        struct ValueMacro: ExtensionMacro {
                            static func expansion() -> [ExtensionDeclSyntax] {
                                ["extension Domain.Value: Swift.Sendable {}"]
                            }
                        }
                        """
                    ),
                    .breach(
                        "unqualified inherited type",
                        at: "Sources/Value Macros/ValueMacro.swift",
                        """
                        struct ValueMacro: ExtensionMacro {
                            static func expansion() -> [ExtensionDeclSyntax] {
                                ["extension Domain.Value: Sendable {}"]
                            }
                        }
                        """
                    ),
                    .passes(
                        "interpolated module selector",
                        at: "Sources/Feature Macros/FeatureMacro.swift",
                        """
                        struct FeatureMacro: MemberAttributeMacro {
                            static func expansion() -> [AttributeSyntax] {
                                ["@\\(raw: moduleName)::FeatureBuilder", "@Swift::MainActor"]
                            }
                        }
                        """
                    ),
                    .breach(
                        "diagnostic message",
                        at: "Sources/Feature Macros/ViewMacro.swift",
                        """
                        struct ViewMacro: PeerMacro {
                            static func expansion() throws -> [DeclSyntax] {
                                context.diagnose(Diagnostic(node: node, message: Note("@View needs a struct")))
                                if bad { throw MacroExpansionErrorMessage("@View requires a view struct.") }
                                return ["@View struct Peer {}"]
                            }
                        }
                        """
                    ),
                    .passes(
                        "alias the expansion declares",
                        at: "Sources/Key Macros/KeyMacro.swift",
                        """
                        struct KeyMacro: PeerMacro {
                            static func expansion() -> [DeclSyntax] {
                                let alias = "\\(access)typealias Value = \\(type)"
                                return ["\\(raw: alias)\\nstatic var testValue: Value { \\(raw: value) }"]
                            }
                        }
                        """
                    ),
                    .passes(
                        "non macro code",
                        at: "Sources/Builder/Builder.swift",
                        """
                        struct Builder {
                            static func expansion() -> Swift.String {
                                "extension Value: Swift.Sendable {}"
                            }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
