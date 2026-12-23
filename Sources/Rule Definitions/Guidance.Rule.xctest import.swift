#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `xctest import`: Self {
            .`xctest import`(reportsDisable: true)
        }

        public static var `xctest import in fork`: Self {
            .`xctest import`(reportsDisable: false)
        }

        public static func `xctest import`(reportsDisable: Bool) -> Self {
            var examples: [Example] = [
                .breach("XCTest", at: "Sources/Framework Core/XCTestImport.swift", "import XCTest"),
                .passes("Testing", at: "Sources/Framework Core/TestingImport.swift", "import Testing"),
                .passes("XCTestHelpers", at: "Sources/Framework Core/XCTestHelpersImport.swift", "import XCTestHelpers"),
            ]
            if reportsDisable {
                examples += [
                    .breach(
                        "SwiftLint disable",
                        at: "Sources/Framework Core/SwiftLintDisable.swift",
                        "// swiftlint:disable:next no_xctest_import\nlet value = 1\n"
                    ),
                    .passes(
                        "other SwiftLint disable",
                        at: "Sources/Framework Core/OtherSwiftLintDisable.swift",
                        "// swiftlint:disable:next force_try\nlet value = 1\n"
                    ),
                ]
            }
            return Self(
                "xctest import",
                statement: "rule.codes tests MUST use Swift Testing, not XCTest.",
                reason: "Replace `import XCTest` + `XCTestCase` subclasses with `import Testing` + `@Test` functions inside "
                    + "`@Suite struct Unit {}` / `@Suite struct \\`Edge Case\\` {}`. XCTest also pulls Foundation transitively, "
                    + "violating `[ARCH-LAYER-007]`.",
                basis: .judgement("TEST-001"),
                fix: nil,
                cases: [
                    .init(
                        "SwiftLint disable",
                        "a `swiftlint:disable` of `no_xctest_import` silences SwiftLint's counterpart of this rule, which only a "
                            + "repository of class fork may suppress. Remove the directive and the XCTest import it covers."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "every import of the XCTest module, and outside a fork a `swiftlint:disable` of `no_xctest_import`; a module "
                        + "whose name only begins with XCTest is passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
