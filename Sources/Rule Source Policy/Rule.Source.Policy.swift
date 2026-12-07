import GitHub
public import Rule_Model
public import Source_Profile

extension Rule.Source {
    public struct Policy: Sendable {

        public let revision: Swift.String
        public let requiredEngines: [Rule_Model::Rule.Source.Engine.ID]
        public let swiftFormat: Document
        public let swiftFormatRepair: Document
        public let swiftLint: Document
        public let swiftLintRules: [Rule_Model::Rule.Source.Rule.ID]
        public let engines: [Engine]
        public let bundles: [Bundle]
        public let externallyStandardizedTargets: [Standard]
        public let negativeControls: [Control]
        public let configuration: Configuration

        public init(revision: Swift.String) {
            self.revision = revision
            self.requiredEngines = [
                .init("swift-format"),
                .init("swiftlint"),
                .init("swift-linter"),
            ]
            self.swiftFormat = .init(
                path: ".swift-format",
                contents: Self.swiftFormatConfiguration,
                schema: "swift-format:1"
            )
            self.swiftFormatRepair = .init(
                path: ".swift-format-repair",
                contents: Self.swiftFormatRepairConfiguration,
                schema: "swift-format:1"
            )
            self.swiftLint = .init(
                path: ".swiftlint.yml",
                contents: Self.swiftLintConfiguration,
                schema: "swiftlint:0.65.1"
            )
            let swiftLintID = Rule_Model::Rule.Source.Engine.ID("swiftlint")
            self.swiftLintRules = Self.swiftLintRuleTokens.map {
                .init(engine: swiftLintID, token: $0)
            }
            self.engines = [
                .init(
                    id: .init("swift-format"),
                    platform: .macOSARM64,
                    version: "main",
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
                    version: "0.65.1",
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
                    version: "6.4.2",
                    revision: "swift-6.4.2-RELEASE",
                    toolchain: "Swift 6.4.2 (swift-6.4.2-RELEASE), swift.org ubuntu24.04 x86_64",
                    schema: "swift-format:main",
                    executable: .init(
                        name: "swift-format",
                        digest: .init(
                            "50a1cb95ded4d8f4ac934649fe2b61b5ccabddace84848b9ffda0b4d9f915883"
                        ),
                        origin: .toolchain(
                            release: "swift-6.4.2-RELEASE",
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
                    version: "0.65.1",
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
                .init("CSS"),
                .init("CSS HTML Rendering"),
                .init("HTML Attributes Rendering"),
            ]
            let linterID = Rule_Model::Rule.Source.Engine.ID("swift-linter")
            let swiftFormatID = Rule_Model::Rule.Source.Engine.ID("swift-format")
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
            let engine = Rule_Model::Rule.Source.Engine.ID("source-policy")
            self.configuration = .init(
                engine: engine,
                predicate: .init(engine: engine, token: "exact-configuration")
            )
        }
    }
}

extension Rule.Source.Policy {
    /// The one pinned engine `id` for `platform`, or `nil` when the policy
    /// declares none, or more than one, for that pair.
    public func engine(
        _ id: Rule_Model::Rule.Source.Engine.ID,
        on platform: Platform
    ) -> Engine? {
        let matches = engines.filter { $0.id == id && $0.platform == platform }
        guard matches.count == 1 else { return nil }
        return matches.first
    }
}

extension Rule.Source.Policy {
    /// The engine rules reported as warnings in `Tests/` and as errors
    /// everywhere else: force-try, force-unwrap and early-exit style.
    ///
    /// Tests fail by trapping, so `try!`, `!` and nested guards are how a
    /// test states "this setup cannot fail". In `Sources/` the same
    /// constructs are crashes shipped to consumers, so they stay errors.
    /// Neither engine can scope a rule by path, so the severity is decided
    /// after measurement, on the finding's own identifier and location.
    internal static let testsOnlyWarningIdentifiers: Swift.Set<Swift.String> = [
        "NeverForceUnwrap",
        "NeverUseForceTry",
        "UseEarlyExits",
        "force_try",
    ]

    /// Whether a finding with `identifier` at `path` is reported as a warning.
    ///
    /// `path` is as the engine reported it, absolute or relative to `root`.
    public func reportsAsWarning(
        identifier: Swift.String,
        // swift-linter:disable:next raw concept
        // REASON: a finding's filePath or fileID as the engine reported it, absolute, relative or a file ID, only classified by prefix against root: File.Path misdescribes a file ID and adds a parse that can fail.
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
    public static let current = Self(revision: "source-enforcement-v3")

    public func linter(
        bundle: Rule.Source.Bundle,
        rules: [Rule_Model::Rule.Source.Rule.ID]
    ) -> Document {
        let compoundIdentifier = Rule_Model::Rule.Source.Rule.ID(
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
            ("revision", JSON(stringLiteral: revision)),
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

    public func profile(
        swiftFormat formatInstallation: (executable: Swift.String, tool: Rule_Model::Rule.Source.Profile.Digest, configurationPath: Swift.String),
        swiftLint lintInstallation: (executable: Swift.String, tool: Rule_Model::Rule.Source.Profile.Digest, configurationPath: Swift.String),
        linter linterInstallation: (executable: Swift.String, tool: Rule_Model::Rule.Source.Profile.Digest, configurationPath: Swift.String),
        bundle: Rule.Source.Bundle,
        linterRules: [Rule_Model::Rule.Source.Rule.ID],
        repository: Rule_Model::Rule.Repository.Coordinate? = nil,
        repair: Swift.Bool = false,
        linterEnvironment: [Swift.String: Swift.String] = [:]
    ) -> Rule_Model::Rule.Source.Profile {
        let (swiftFormatExecutable, swiftFormatTool, swiftFormatConfigurationPath) = formatInstallation
        let (swiftLintExecutable, swiftLintTool, swiftLintConfigurationPath) = lintInstallation
        let (linterExecutable, linterTool, linterConfigurationPath) = linterInstallation
        let swiftFormatID = Rule_Model::Rule.Source.Engine.ID("swift-format")
        let swiftLintID = Rule_Model::Rule.Source.Engine.ID("swiftlint")
        let linterID = Rule_Model::Rule.Source.Engine.ID("swift-linter")
        let formatConfiguration = repair ? swiftFormatRepair : swiftFormat
        return Rule_Model::Rule.Source.Profile(
            revision: revision,
            engines: [
                .init(
                    id: swiftFormatID,
                    executable: swiftFormatExecutable,
                    tool: swiftFormatTool,
                    configuration: formatConfiguration.digest,
                    configurationPath: swiftFormatConfigurationPath,
                    artifactKinds: [.swift],
                    rules: [.init(engine: swiftFormatID, token: "format")]
                ),
                .init(
                    id: swiftLintID,
                    executable: swiftLintExecutable,
                    tool: swiftLintTool,
                    configuration: swiftLint.digest,
                    configurationPath: swiftLintConfigurationPath,
                    artifactKinds: [.swift],
                    rules: swiftLintRules
                ),
                .init(
                    id: linterID,
                    executable: linterExecutable,
                    tool: linterTool,
                    configuration: linter(bundle: bundle, rules: linterRules).digest,
                    configurationPath: linterConfigurationPath,
                    environment: ["SWIFT_LINTER_BUNDLE": bundle.token].merging(
                        repository.map { [Rule_Model::Rule.Repository.Coordinate.variable: $0.description] } ?? [:],
                        uniquingKeysWith: { bundle, _ in bundle }
                    ).merging(linterEnvironment, uniquingKeysWith: { policy, _ in policy }),
                    artifactKinds: [.swift],
                    rules: linterRules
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
    /// The exact SwiftLint 0.65.1 predicates enabled by
    /// ``swiftLintConfiguration``. Configured custom predicates use their
    /// emitted identifiers rather than SwiftLint's aggregate catalog row.
    internal static let swiftLintRuleTokens: [Swift.String] = [
        "attribute_name_spacing",
        "blanket_disable_command",
        "block_based_kvo",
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
        "no_xctestcase_subclass",
        "exports_swift_strict_shape",
        "swift_error_qualification",
        "no_existential_throws",
        "no_tag_suffix_phantom",
        "options_not_flags",
        "no_impl_obj_inst_bindings",
        "no_unsafe_block_form",
        "no_typed_catch_let_error_where",
        "no_thread_ismainthread_in_primitives",
        "no_macros_test_support_legacy",
        "workaround_marker_present",
        "no_int_bitpattern_arithmetic",
    ].sorted()
}
