#if Command
    import Git
    package import Path
    package import Rule
    package import Source_Profile
    package import Version

    extension Rule.Source {
        package struct Policy: Sendable {

            package let revision: Version.Opaque
            package let requiredEngines: [Rule::Rule.Source.Engine.ID]
            package let format: Format
            package let lint: Lint
            package let engines: [Engine]
            package let bundles: [Bundle]
            package let externallyStandardizedTargets: [Standard]
            package let negativeControls: [Control]
            package let configuration: Configuration

            package init(revision: Version.Opaque) {
                self.revision = revision
                self.requiredEngines = [
                    .init("swift-format"),
                    .init("swiftlint"),
                    .init("swift-linter"),
                ]
                self.format = .init(
                    document: .init(
                        path: ".swift-format",
                        contents: Self.swiftFormatConfiguration,
                        schema: "swift-format:1"
                    ),
                    repair: .init(
                        path: ".swift-format-repair",
                        contents: Self.swiftFormatRepairConfiguration,
                        schema: "swift-format:1"
                    )
                )
                let swiftLintID = Rule::Rule.Source.Engine.ID("swiftlint")
                let swiftLintRules = Self.swiftLintRuleTokens.map {
                    Rule::Rule.Source.Check.ID(engine: swiftLintID, token: $0)
                }
                self.lint = .init(
                    document: .init(
                        path: ".swiftlint.yml",
                        contents: Self.swiftLintConfiguration,
                        schema: "swiftlint:0.65.1"
                    ),
                    rules: swiftLintRules,
                    correctable: swiftLintRules.filter {
                        !Self.swiftLintUncorrectedRules.contains($0.token)
                    }
                )
                self.engines = [
                    .init(
                        id: .init("swift-format"),
                        platform: .macOSARM64,
                        version: .branch("main"),
                        revision: "27B52",
                        toolchain: "Xcode 27.2 (27B52)",
                        schema: "swift-format:main",
                        executable: .init(
                            name: "swift-format",
                            digest: .init(
                                "475d31f48c068e4ebc05870bc0f1ae7e9bb8cae1520e1053212aa91b8d7b7d34"
                            ),
                            origin: .xcode(
                                application: "/Applications/Xcode_27.2.app",
                                version: "27.2",
                                relativePath:
                                    "Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-format"
                            )
                        ),
                        manifest: nil,
                        inventory: nil,
                        checksums: nil
                    ),
                    .init(
                        id: swiftLintID,
                        platform: .macOSARM64,
                        version: .release(.init(major: 0, minor: 65, patch: 1)),
                        revision: "0.65.1",
                        toolchain: "portable SwiftLint release",
                        schema: "swiftlint-json:0.65.1",
                        executable: .init(
                            name: "swiftlint",
                            digest: .init(
                                "52112ece2dfa99c2442a1367f9a365d43784714cf224c3675bf8bc2f18ebd7c8"
                            ),
                            origin: .releaseArchive(
                                base: "https://github.com/realm/SwiftLint/releases/download/0.65.1",
                                archive: "portable_swiftlint.zip",
                                digest: .init(
                                    "c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0"
                                ),
                                member: "swiftlint"
                            )
                        ),
                        manifest: nil,
                        inventory: nil,
                        checksums: nil
                    ),
                    .init(
                        id: .init("swift-format"),
                        platform: .linuxX86_64,
                        version: .release(.init(major: 6, minor: 4, patch: 4)),
                        revision: "swift-6.4.4-RELEASE",
                        toolchain: "Swift 6.4.4 (swift-6.4.4-RELEASE), swift.org ubuntu24.04 x86_64",
                        schema: "swift-format:main",
                        executable: .init(
                            name: "swift-format",
                            digest: .init(
                                "9eb3b9abafdea4d5b0d5f843b5ba0dd78913443eef62ee31052034c472eb90d1"
                            ),
                            origin: .toolchain(
                                release: "swift-6.4.4-RELEASE",
                                distribution: "ubuntu24.04",
                                executable: "swift-format"
                            )
                        ),
                        manifest: nil,
                        inventory: nil,
                        checksums: nil
                    ),
                    .init(
                        id: swiftLintID,
                        platform: .linuxX86_64,
                        version: .release(.init(major: 0, minor: 65, patch: 1)),
                        revision: "0.65.1",
                        toolchain: "SwiftLint release, Linux amd64",
                        schema: "swiftlint-json:0.65.1",
                        executable: .init(
                            name: "swiftlint",
                            digest: .init(
                                "3384e7a44d6f2b6f9820404111e2a777b08ba99de087979ed40f6832efc073f5"
                            ),
                            origin: .releaseArchive(
                                base: "https://github.com/realm/SwiftLint/releases/download/0.65.1",
                                archive: "swiftlint_linux_amd64.zip",
                                digest: .init(
                                    "caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d"
                                ),
                                member: "swiftlint"
                            )
                        ),
                        manifest: nil,
                        inventory: nil,
                        checksums: nil
                    ),
                ]
                self.bundles = Bundle.allCases
                self.externallyStandardizedTargets = [
                    .init("ASCII"),
                    .init("ASCII Code"),
                    .init("CSS"),
                    .init("HTML"),
                    .init("HTML CSS"),
                ]
                let linterID = Rule::Rule.Source.Engine.ID("swift-linter")
                let swiftFormatID = Rule::Rule.Source.Engine.ID("swift-format")
                self.negativeControls = [
                    .init(
                        repository: .init(owner: "rule-codes", name: "linter"),
                        path: "Tests/Fixtures/runner-controls/error/Sources/Naming Core/ImplBinding.swift",
                        rule: .init(engine: linterID, token: "variable named impl")
                    ),
                    .init(
                        repository: .init(owner: "rule-codes", name: "cursor"),
                        path: "Tests/Cursor Tests/Fixtures/Double Consume Output.swift",
                        rule: .init(engine: swiftFormatID, token: "format"),
                        findings: 1
                    ),
                    .init(
                        repository: .init(owner: "rule-codes", name: "cursor"),
                        path: "Tests/Cursor Tests/Fixtures/Escape Borrowed Output.swift",
                        rule: .init(engine: swiftFormatID, token: "format"),
                        findings: 1
                    ),
                    .init(
                        repository: .init(owner: "rule-codes", name: "cursor"),
                        path: "Tests/Cursor Tests/Fixtures/Mutate Backing With Live Output.swift",
                        rule: .init(engine: swiftFormatID, token: "format"),
                        findings: 1
                    ),
                    .init(
                        repository: .init(owner: "rule-codes", name: "cursor"),
                        path: "Tests/Cursor Tests/Fixtures/Mutate Cursor With Live Output.swift",
                        rule: .init(engine: swiftFormatID, token: "format"),
                        findings: 1
                    ),
                    .init(
                        repository: .init(owner: "rule-codes", name: "cursor"),
                        path: "Tests/Cursor Tests/Fixtures/Valid Borrowed Replay.swift",
                        rule: .init(engine: swiftFormatID, token: "format"),
                        findings: 2
                    ),
                    .init(
                        repository: .init(owner: "rule-codes", name: "cursor"),
                        path: "Tests/Cursor Tests/Fixtures/Valid Owned Replay.swift",
                        rule: .init(engine: swiftFormatID, token: "format"),
                        findings: 2
                    ),
                ]
                let engine = Rule::Rule.Source.Engine.ID("source-policy")
                self.configuration = .init(
                    engine: engine,
                    predicate: .init(engine: engine, token: "exact-configuration")
                )
            }
        }
    }

    extension Rule.Source.Policy {
        package func engine(
            _ id: Rule::Rule.Source.Engine.ID,
            on platform: Platform
        ) -> Engine? {
            let matches = engines.filter { $0.id == id && $0.platform == platform }
            guard matches.count == 1 else { return nil }
            return matches.first
        }
    }

    extension Rule.Source.Policy {
        internal static let testsOnlyWarningIdentifiers: Swift.Set<Swift.String> = [
            "NeverForceUnwrap",
            "NeverUseForceTry",
            "UseEarlyExits",
            "force_try",
        ]

        package static let followedRules: [Swift.String: Swift.String] = [
            "no_xctest_import": "xctest import"
        ]

        package func reports(
            warning identifier: Swift.String,
            path: Swift.String,
            root: Swift.String
        ) -> Swift.Bool {
            guard Self.testsOnlyWarningIdentifiers.contains(identifier) else { return false }
            let prefix = root.hasSuffix("/") ? root : root + "/"
            let relative = path.hasPrefix(prefix) ? Swift.String(path.dropFirst(prefix.count)) : path
            return relative.hasPrefix("Tests/")
        }
    }

    extension Rule.Source.Policy {
        package static let current = Self(revision: "source-enforcement-v3")

        package func linter(
            bundle: Rule.Source.Bundle,
            rules: [Rule::Rule.Source.Check.ID]
        ) -> Document {
            let compoundIdentifier = Rule::Rule.Source.Check.ID(
                engine: .init("swift-linter"),
                token: "compound identifier"
            )
            let applicability: JSON =
                if rules.contains(compoundIdentifier) {
                    .array([
                        .object([
                            ("rule", JSON(stringLiteral: compoundIdentifier.token)),
                            (
                                "excludedTargets",
                                .array(
                                    externallyStandardizedTargets.sorted {
                                        $0.identity < $1.identity
                                    }.map { target in
                                        .object([
                                            ("identity", JSON(stringLiteral: target.identity)),
                                            ("sourceRoot", JSON(stringLiteral: target.sourceRoot)),
                                        ])
                                    }
                                )
                            ),
                        ])
                    ])
                } else {
                    .array([])
                }
            let document = JSON.object([
                ("schema", 2),
                ("revision", JSON(stringLiteral: revision.value)),
                ("bundle", JSON(stringLiteral: bundle.token)),
                ("applicability", applicability),
                (
                    "rules",
                    .array(
                        rules.map(\.token).sorted().map(JSON.init(stringLiteral:))
                    )
                ),
            ])
            return .init(
                path: "source-linter-profile.json",
                contents: document.serialize(layout: false ? .indented : .compacted) + "\n",
                schema: "swift-linter-profile:2"
            )
        }

        package func profile(
            format formatInstallation: (executable: Swift.String, tool: Rule::Rule.Source.Profile.Digest, configuration: Path::Path),
            lint lintInstallation: (executable: Swift.String, tool: Rule::Rule.Source.Profile.Digest, configuration: Path::Path),
            linter linterInstallation: (executable: Swift.String, tool: Rule::Rule.Source.Profile.Digest, configuration: Path::Path),
            bundle: Rule.Source.Bundle,
            linterRules: [Rule::Rule.Source.Check.ID],
            repository: Rule::Rule.Repository.Coordinate? = nil,
            repair: Swift.Bool = false,
            linterEnvironment: [Swift.String: Swift.String] = [:]
        ) -> Rule::Rule.Source.Profile {
            let (swiftFormatExecutable, swiftFormatTool, swiftFormatConfigurationPath) = formatInstallation
            let (swiftLintExecutable, swiftLintTool, swiftLintConfigurationPath) = lintInstallation
            let (linterExecutable, linterTool, linterConfigurationPath) = linterInstallation
            let swiftFormatID = Rule::Rule.Source.Engine.ID("swift-format")
            let swiftLintID = Rule::Rule.Source.Engine.ID("swiftlint")
            let linterID = Rule::Rule.Source.Engine.ID("swift-linter")
            let formatConfiguration = repair ? format.repair : format.document
            return Rule::Rule.Source.Profile(
                revision: revision,
                engines: [
                    .init(
                        id: swiftFormatID,
                        executable: swiftFormatExecutable,
                        tool: swiftFormatTool,
                        artifactKinds: [.swift],
                        rules: [.init(engine: swiftFormatID, token: "format")],
                        configuration: .init(digest: formatConfiguration.digest, path: swiftFormatConfigurationPath)
                    ),
                    .init(
                        id: swiftLintID,
                        executable: swiftLintExecutable,
                        tool: swiftLintTool,
                        artifactKinds: [.swift],
                        rules: lint.rules,
                        configuration: .init(digest: lint.document.digest, path: swiftLintConfigurationPath)
                    ),
                    .init(
                        id: linterID,
                        executable: linterExecutable,
                        tool: linterTool,
                        environment: ["SWIFT_LINTER_BUNDLE": bundle.token].merging(
                            repository.map { [Rule::Rule.Repository.Coordinate.variable: $0.description] } ?? [:],
                            uniquingKeysWith: { bundle, _ in bundle }
                        ).merging(linterEnvironment, uniquingKeysWith: { policy, _ in policy }),
                        artifactKinds: [.swift],
                        rules: linterRules,
                        configuration: .init(digest: linter(bundle: bundle, rules: linterRules).digest, path: linterConfigurationPath)
                    ),
                ]
            )
        }
    }

    extension Rule.Source.Policy {
        internal static let swiftFormatRules: [(Swift.String, Swift.Bool)] = [
            ("AlwaysUseLowerCamelCase", false),
            ("AmbiguousTrailingClosureOverload", false),
            ("AvoidRetroactiveConformances", true),
            ("DoNotUseSemicolons", true),
            ("DontRepeatTypeInStaticProperties", true),
            ("FileScopedDeclarationPrivacy", true),
            ("FullyIndirectEnum", true),
            ("GroupNumericLiterals", true),
            ("IdentifiersMustBeASCII", false),
            ("NeverForceUnwrap", true),
            ("NeverUseForceTry", true),
            ("NeverUseImplicitlyUnwrappedOptionals", true),
            ("NoAccessLevelOnExtensionDeclaration", true),
            ("NoAssignmentInExpressions", true),
            ("NoBlockComments", true),
            ("NoCasesWithOnlyFallthrough", true),
            ("NoEmptyTrailingClosureParentheses", true),
            ("NoLabelsInCasePatterns", true),
            ("NoLeadingUnderscores", false),
            ("NoParensAroundConditions", true),
            ("NoPlaygroundLiterals", true),
            ("NoVoidReturnOnFunctionSignature", true),
            ("OneCasePerLine", true),
            ("OneVariableDeclarationPerLine", true),
            ("OnlyOneTrailingClosureArgument", false),
            ("OrderedImports", true),
            ("ReplaceForEachWithForLoop", false),
            ("ReturnVoidInsteadOfEmptyTuple", true),
            ("UseEarlyExits", true),
            ("UseLetInEveryBoundCaseVariable", true),
            ("UseShorthandTypeNames", false),
            ("UseSingleLinePropertyGetter", true),
            ("UseSynthesizedInitializer", false),
            ("UseTripleSlashForDocumentationComments", true),
            ("UseWhereClausesInForLoops", false),
        ]

        internal static let swiftFormatCorrectableRules: Swift.Set<Swift.String> = [
            "DoNotUseSemicolons",
            "FileScopedDeclarationPrivacy",
            "FullyIndirectEnum",
            "GroupNumericLiterals",
            "NoAccessLevelOnExtensionDeclaration",
            "NoAssignmentInExpressions",
            "NoCasesWithOnlyFallthrough",
            "NoEmptyTrailingClosureParentheses",
            "NoLabelsInCasePatterns",
            "NoParensAroundConditions",
            "NoVoidReturnOnFunctionSignature",
            "OneCasePerLine",
            "OneVariableDeclarationPerLine",
            "OrderedImports",
            "ReturnVoidInsteadOfEmptyTuple",
            "UseLetInEveryBoundCaseVariable",
            "UseSingleLinePropertyGetter",
        ]

        internal static let swiftFormatConfiguration: Swift.String =
            configuration(rules: swiftFormatRules)

        internal static let swiftFormatRepairConfiguration: Swift.String =
            configuration(
                rules: swiftFormatRules.map { rule in
                    (rule.0, rule.1 && swiftFormatCorrectableRules.contains(rule.0))
                }
            )

        private static func configuration(
            rules: [(Swift.String, Swift.Bool)]
        ) -> Swift.String {
            let document = JSON.object([
                ("version", 1),
                ("lineLength", 200),
                ("indentation", JSON.object([("spaces", 4)])),
                ("maximumBlankLines", 1),
                ("respectsExistingLineBreaks", true),
                ("lineBreakBeforeControlFlowKeywords", false),
                ("lineBreakBeforeEachArgument", true),
                ("lineBreakBeforeEachGenericRequirement", true),
                ("prioritizeKeepingFunctionOutputTogether", true),
                ("indentConditionalCompilationBlocks", true),
                ("indentSwitchCaseLabels", false),
                ("spacesAroundRangeFormationOperators", false),
                ("fileScopedDeclarationPrivacy", JSON.object([("accessLevel", "private")])),
                ("rules", JSON.object(rules.map { ($0.0, JSON(booleanLiteral: $0.1)) })),
            ])
            return document.serialize(layout: true ? .indented : .compacted) + "\n"
        }
    }

    extension Rule.Source.Policy {
        internal static let swiftLintUncorrectedRules: Swift.Set<Swift.String> = [
            "redundant_nil_coalescing",
            "syntactic_sugar",
        ]

        internal static let swiftLintRuleTokens: [Swift.String] = [
            "attribute_name_spacing",
            "blanket_disable_command",
            "class_delegate_protocol",
            "closing_brace",
            "closure_spacing",
            "colon",
            "comment_spacing",
            "compiler_protocol_init",
            "computed_accessors_order",
            "contains_over_filter_is_empty",
            "control_statement",
            "deployment_target",
            "direct_return",
            "discouraged_direct_init",
            "duplicate_conditions",
            "duplicate_enum_cases",
            "duplicate_imports",
            "duplicated_key_in_dictionary_literal",
            "dynamic_inline",
            "empty_enum_arguments",
            "empty_parameters",
            "empty_parentheses_with_trailing_closure",
            "empty_string",
            "explicit_init",
            "fatal_error_message",
            "first_where",
            "flatmap_over_map_reduce",
            "force_cast",
            "force_try",
            "generic_type_name",
            "implicit_getter",
            "inclusive_language",
            "invalid_swiftlint_command",
            "invisible_character",
            "is_disjoint",
            "joined_default_parameter",
            "last_where",
            "leading_whitespace",
            "legacy_cggeometry_functions",
            "legacy_constant",
            "legacy_constructor",
            "legacy_hashing",
            "legacy_nsgeometry_functions",
            "legacy_random",
            "mark",
            "modifier_order",
            "multiple_closures_with_trailing_closure",
            "no_fallthrough_only",
            "no_space_in_method_call",
            "non_optional_string_data_conversion",
            "notification_center_detachment",
            "ns_number_init_as_function_reference",
            "nsobject_prefer_isequal",
            "operator_usage_whitespace",
            "orphaned_doc_comment",
            "overridden_super_call",
            "prefer_type_checking",
            "prefer_zero_over_explicit_init",
            "private_over_fileprivate",
            "private_unit_test",
            "protocol_property_accessors_order",
            "reduce_boolean",
            "redundant_nil_coalescing",
            "redundant_objc_attribute",
            "redundant_self",
            "redundant_sendable",
            "redundant_set_access_control",
            "redundant_string_enum_value",
            "redundant_void_return",
            "return_arrow_whitespace",
            "self_in_property_initialization",
            "shorthand_operator",
            "shorthand_optional_binding",
            "statement_position",
            "static_over_final_class",
            "superfluous_disable_command",
            "switch_case_alignment",
            "syntactic_sugar",
            "trailing_newline",
            "trailing_semicolon",
            "trailing_whitespace",
            "unavailable_condition",
            "unneeded_break_in_switch",
            "unneeded_override",
            "unneeded_parentheses_in_closure_argument",
            "unneeded_synthesized_initializer",
            "unused_closure_parameter",
            "unused_control_flow_label",
            "unused_enumerated",
            "unused_optional_binding",
            "unused_setter_value",
            "valid_ibinspectable",
            "vertical_parameter_alignment",
            "vertical_whitespace",
            "vertical_whitespace_between_cases",
            "void_function_in_ternary",
            "void_return",
            "xctfail_message",
            "no_xctest_import",
            "exports_swift_strict_shape",
            "swift_error_qualification",
            "no_existential_throws",
            "no_tag_suffix_phantom",
            "options_not_flags",
            "no_impl_obj_inst_bindings",
            "no_unsafe_block_form",
            "no_typed_catch_let_error_where",
            "no_macros_test_support_legacy",
            "workaround_marker_present",
            "no_int_bitpattern_arithmetic",
        ].sorted()
    }
#endif
