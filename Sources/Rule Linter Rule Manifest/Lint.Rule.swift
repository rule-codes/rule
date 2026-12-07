public import Lint
internal import Package
public import Rule_Model
package import SwiftSyntax
internal import File_System
internal import Linter_Rule_Scope
internal import SwiftParser
internal import Rule_Repository_Policy

extension Lint.Rule {
    /// I7: in a package with a primary target, a target outside the primary target's closure takes a product from a
    /// package the closure does not reach only under a trait condition, one trait per such target, named for the
    /// peer when the target is glue to one package. A macro's declarations, its macro target and its implementation
    /// share one trait. A target is glue to its one peer only when no other such target takes that peer. While rule-codes/toolchain-issues#1 is open, a target meets the rule by gating its source with
    /// that trait and keeping its product dependency unconditional (`trait conditional product dependency`). Not judged here: that a trait of a target that is glue to
    /// several packages, or to none, is named for the target's role.
    public static let `untraited partial dependency` = Lint.Rule(
        id: "untraited partial dependency",
        default: .warning,
        controls: [
            .init(
                id: "untraited partial dependency one of two products",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"])], targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Glob\", dependencies: [.target(name: \"Owner\"), "
                    + ".product(name: \"Glob\", package: \"swift-glob\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "untraited partial dependency trait gated",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"])], traits: ["
                    + ".trait(name: \"Glob\")], targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Glob\", dependencies: [.target(name: \"Owner\"), "
                    + ".product(name: \"Glob\", package: \"swift-glob\", "
                    + "condition: .when(traits: [\"Glob\"]))])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "untraited partial dependency shared core",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"])], targets: ["
                    + ".target(name: \"Owner Core\", dependencies: [.product(name: \"Span\", package: \"swift-span\")]), "
                    + ".target(name: \"Owner\", dependencies: [.target(name: \"Owner Core\")]), "
                    + ".target(name: \"Owner Glob\", dependencies: [.target(name: \"Owner Core\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "untraited partial dependency test support reaching only the primary target",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Test Support\", targets: [\"Owner Test Support\"])], targets: ["
                    + ".target(name: \"Owner\", dependencies: [.product(name: \"Span\", package: \"swift-span\")]), "
                    + ".target(name: \"Owner Test Support\", dependencies: [.target(name: \"Owner\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "untraited partial dependency test support is judged",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Test Support\", targets: [\"Owner Test Support\"])], targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Test Support\", dependencies: [.target(name: \"Owner\"), "
                    + ".product(name: \"Testing Support\", package: \"swift-testing-support\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "untraited partial dependency primary target needs it",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Core\", targets: [\"Owner Core\"])], targets: ["
                    + ".target(name: \"Owner Core\"), "
                    + ".target(name: \"Owner\", dependencies: [.target(name: \"Owner Core\"), "
                    + ".product(name: \"Span\", package: \"swift-span\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "untraited partial dependency no primary target",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner Kernel\", targets: [\"Owner Kernel\"]), "
                    + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"])], targets: ["
                    + ".target(name: \"Owner Kernel\"), "
                    + ".target(name: \"Owner Glob\", dependencies: ["
                    + ".product(name: \"Glob\", package: \"swift-glob\")])])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "untraited partial dependency outside manifest",
                source: "let dependency = Target.Dependency.product(name: \"Glob\", package: \"swift-glob\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard graph.primaryTarget != nil else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            let sources = ManifestPackageSources.of(source)
            let findings = manifestUntraitedPartialDependencyFindings(
                graph,
                gate: { target in
                    manifestTargetSourceGate(target, in: sources)
                }
            ).map { finding in
                let location = source.converter.location(for: finding.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "untraited partial dependency",
                    message: finding.message
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        }
    )
}

extension Lint.Rule {
    /// I4, first half: a library's root package has a regular target whose name claims the concept the package's
    /// name claims, and a library product of that name.
    public static let `no primary target` = Lint.Rule(
        id: "no primary target",
        default: .warning,
        controls: [
            .init(
                id: "no primary target product holds a target of another name",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner Kernel\"])], targets: ["
                    + ".target(name: \"Owner Kernel\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "no primary target primary target without a product",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"])], targets: ["
                    + ".target(name: \"Owner\"), .target(name: \"Owner Glob\", dependencies: [\"Owner\"])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "no primary target only a macro product",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner Macro\", targets: [\"Owner Macro\"])], targets: ["
                    + ".target(name: \"Owner Macro\", dependencies: [\"Owner Macro Plugin\"]), "
                    + ".macro(name: \"Owner Macro Plugin\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "no primary target primary product and target",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: [.target(name: \"Owner\")])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "no primary target no library",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".executable(name: \"owner\", targets: [\"Owner CLI\"])], targets: ["
                    + ".executableTarget(name: \"Owner CLI\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "no primary target nested package",
                source: "let package = Package(name: \"fixture\", products: ["
                    + ".library(name: \"Fixture Kernel\", targets: [\"Fixture Kernel\"])], targets: ["
                    + ".target(name: \"Fixture Kernel\")])",
                path: "Tests/Fixtures/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootManifest(source),
                manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard !graph.products.isEmpty, let name = graph.name, let position = graph.namePosition else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            guard let message = manifestNoPrimaryTargetMessage(graph, package: name) else {
                return Lint.Rule.Observation(findings: [], coverage: coverage)
            }
            let location = source.converter.location(for: position)
            let finding = Diagnostic.Record(
                location: Source.Location(
                    fileID: source.file.name.id,
                    filePath: source.file.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "no primary target",
                message: message
            )
            return Lint.Rule.Observation(findings: [finding], coverage: coverage)
        }
    )
}

extension Lint.Rule {
    /// I4, second half: a library product that is not the primary product is named `<Primary> <Role>`. Asked only
    /// where a primary product exists.
    public static let `product name` = Lint.Rule(
        id: "product name",
        default: .warning,
        controls: [
            .init(
                id: "product name without the primary name",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Glob Support\", targets: [\"Glob Support\"])], targets: ["
                    + ".target(name: \"Owner\"), .target(name: \"Glob Support\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product name primary and role",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"]), "
                    + ".library(name: \"Owner Test Support\", targets: [\"Owner Test Support\"])], targets: ["
                    + ".target(name: \"Owner\"), .target(name: \"Owner Glob\"), .target(name: \"Owner Test Support\")])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "product name glued to the primary name",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"OwnerGlob\", targets: [\"OwnerGlob\"])], targets: ["
                    + ".target(name: \"Owner\"), .target(name: \"OwnerGlob\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product name without a primary product",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner Kernel\", targets: [\"Owner Kernel\"]), "
                    + ".library(name: \"Glob Support\", targets: [\"Glob Support\"])], targets: ["
                    + ".target(name: \"Owner Kernel\"), .target(name: \"Glob Support\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootManifest(source),
                manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard let primary = graph.primaryProduct else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            let findings = graph.products.filter { product in
                product.name != primary.name && !(product.name.hasPrefix(primary.name + " ") && product.name.count > primary.name.count + 1)
            }.map { product in
                let location = source.converter.location(for: product.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "product name",
                    message: "[product name] [I4]: a library product that is not the primary product is named "
                        + "`<Primary> <Role>`. `\(product.name)` does not begin with `\(primary.name) `; name it "
                        + "`\(primary.name)` and its role in words."
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        }
    )
}

extension Lint.Rule {
    /// A regular target named `<X> Primitive`, `<X> Core`, `<X> Shared`, `<X> Protocol` or `<X> Namespace` is a stratum
    /// when `<X>` claims the concept of the package, of another of its targets, or of a public type or typealias the
    /// package declares. A stratum is a position in a stack, not a role, and is never a target: it folds into the
    /// target it is a stratum of, also when a product exposes it. A macro's implementation target folds into its
    /// macro target.
    public static let `stratum target` = Lint.Rule(
        id: "stratum target",
        default: .warning,
        controls: [
            .init(
                id: "stratum target core of the primary target",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".library(name: \"Owner Core\", targets: [\"Owner Core\"])], targets: ["
                    + ".target(name: \"Owner Core\"), .target(name: \"Owner\", dependencies: [\"Owner Core\"])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "stratum target a part's own name",
                source: "let package = Package(name: \"swift-sigma\", products: ["
                    + ".library(name: \"Sigma\", targets: [\"Sigma\"]), "
                    + ".library(name: \"Sigma Dublin Core\", targets: [\"Sigma Dublin Core\"])], targets: ["
                    + ".target(name: \"Sigma\"), .target(name: \"Sigma Dublin Core\", dependencies: [\"Sigma\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "stratum target macro implementation",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\", dependencies: [\"Owner Macro\"]), "
                    + ".macro(name: \"Owner Macro\", dependencies: [\"Owner Macro Core\"]), "
                    + ".target(name: \"Owner Macro Core\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "stratum target outside manifest",
                source: "let target = Target.target(name: \"Owner Core\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            var types: [Package.Concept: [Swift::String]] = [:]
            if let sources = ManifestPackageSources.of(source) {
                for (path, facts) in sources.facts {
                    for declaration in facts.declarations where declaration.isPublic && declaration.kind != .macro {
                        let owner = sources.target(containing: path)?.name ?? ""
                        types[Package.Concept(type: declaration.path), default: []].append(owner)
                    }
                }
            }
            let findings = manifestStratumTargetFindings(graph, types: types).map { finding in
                let location = source.converter.location(for: finding.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "stratum target",
                    message: finding.message
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        }
    )
}

extension Lint.Rule {

    public static let `package policy revision 1` = Lint.Rule(
        id: "package policy revision 1",
        default: .error,
        controls: [
            .init(
                id: "package policy revision 1 tools 63",
                source: "// swift-tools-version: 6.3\nimport PackageDescription\n"
                    + "let package = Package(name: \"Fixture\", targets: [], swiftLanguageModes: [.v6])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "package policy revision 1 tools 64",
                source: "// swift-tools-version: 6.4\nimport PackageDescription\n"
                    + "let package = Package(name: \"Fixture\", targets: [], swiftLanguageModes: [.v6])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "package policy revision 1 no target settings",
                source: "// swift-tools-version: 6.4\nimport PackageDescription\n"
                    + "let package = Package(name: \"Fixture\", targets: [.target(name: \"Fixture\")], swiftLanguageModes: [.v6])",
                path: "Package.swift",
                expectation: .findings(7)
            ),
            .init(
                id: "package policy revision 1 settings loop without macro exclusion",
                source: "// swift-tools-version: 6.4\nimport PackageDescription\n"
                    + "let package = Package(name: \"Fixture\", targets: [.target(name: \"Fixture\")], swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [.strictMemorySafety(), "
                    + ".enableUpcomingFeature(\"ExistentialAny\"), .enableUpcomingFeature(\"InternalImportsByDefault\"), "
                    + ".enableUpcomingFeature(\"MemberImportVisibility\"), .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"), "
                    + ".enableExperimentalFeature(\"Lifetimes\"), .enableUpcomingFeature(\"InferIsolatedConformances\")]\n}",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "package policy revision 1 nested non-manifest",
                source: "// swift-tools-version: 6.3\n",
                path: "Tests/Fixtures/plain/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "package policy revision 1 nested manifest",
                source: "// swift-tools-version: 6.3\nimport PackageDescription\n"
                    + "let package = Package(name: \"Fixture\", targets: [], swiftLanguageModes: [.v6])",
                path: "Tests/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "package policy revision 1 versioned manifest",
                source: "// swift-tools-version: 6.4\nimport PackageDescription\n"
                    + "let package = Package(name: \"Fixture\", targets: [], swiftLanguageModes: [.v6])",
                path: "Package@swift-6.4.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .measured,
                    applicability: .inapplicable
                )
            }

            let inspection = ManifestPackagePolicyInspection(source.tree)
            if let reason = inspection.unmeasuredReason {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .unmeasured(.unsupportedSourceShape(reason))
                )
            }

            let location = Source.Location(
                fileID: source.file.name.id,
                filePath: source.file.name.path,
                line: 1,
                column: 1
            )
            var findings: [Diagnostic.Record] = []

            func require(_ condition: Swift::Bool, _ message: Swift::String) {
                guard !condition else { return }
                findings.append(
                    Diagnostic.Record(
                        location: location,
                        severity: severity,
                        identifier: "package policy revision 1",
                        message: "[package policy revision 1]: \(message)"
                    )
                )
            }

            require(
                inspection.toolsVersionIs64,
                "the manifest must declare `swift-tools-version: 6.4`."
            )
            require(
                inspection.languageModeIsV6,
                "the package must declare `swiftLanguageModes: [.v6]`."
            )
            for platform in inspection.applePlatformsNotAtV27.sorted() {
                require(
                    false,
                    "the declared Apple platform `\(platform)` must use minimum `.v27`."
                )
            }
            if inspection.hasOrdinaryTargets {
                for setting in inspection.missingOrdinaryTargetSettings.sorted() {
                    require(
                        false,
                        "every ordinary Swift target must receive `\(setting)`."
                    )
                }
            }

            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

extension Lint.Rule {
    /// The rule for a repository that is public (`public`) or not: one whose `.github/metadata.yaml` states
    /// `visibility: private` holds no licence file, and the rule reads nothing there (rule-codes/rule#47).
    public static func `commercial license`(public published: Swift::Bool) -> Lint.Rule {
        guard !published else { return .`commercial license` }
        return Lint.Rule.`commercial license`.unpublished(control: "commercial license private repository")
    }

    public static let `commercial license` = Lint.Rule(
        id: "commercial license",
        default: .warning,
        controls: [
            .init(
                id: "commercial license present",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text(agpl),
                documents: ["README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md"]
            ),
            .init(
                id: "commercial license missing",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text(agpl),
                documents: ["README.md", "LICENSE.md"]
            ),
            .init(
                id: "commercial license in a nested folder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text(agpl),
                documents: ["README.md", "LICENSE.md", "Docs/LICENSE-COMMERCIAL.md"]
            ),
            .init(
                id: "commercial license unread",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "commercial license nested manifest",
                source: "let package = Package(name: \"Runner\")",
                path: "Runner/Package.swift",
                expectation: .clean,
                applicability: .inapplicable,
                license: .absent
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying), source.index.license != .unread
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            guard !source.index.documents.contains(Rule_Model::Rule.Markdown.commercialLicense) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured)
            }
            let finding = Diagnostic.Record(
                location: Source.Location(
                    fileID: source.file.name.id,
                    filePath: source.file.name.path,
                    line: 1,
                    column: 1
                ),
                severity: severity,
                identifier: "commercial license",
                message: "[commercial license]: every package carries the commercial licence beside the AGPL, in "
                    + "`LICENSE-COMMERCIAL.md` at its root; the package has none. Copy the file from any package of "
                    + "rule-codes."
            )
            return Lint.Rule.Observation(findings: [finding], coverage: .measured)
        }
    )
}

extension Lint.Rule {
    /// While rule-codes/toolchain-issues#1 is open, no `.product(...)` target dependency carries
    /// `condition: .when(traits: [...])`: SwiftPM cannot resolve a package the graph reaches with two trait sets when a
    /// trait gates a dependency. A trait still gates its target's source with `#if`. Removed, and the conditions may
    /// come back, when rule-codes/toolchain-issues#1 is fixed.
    public static let `trait conditional product dependency` = Lint.Rule(
        id: "trait conditional product dependency",
        default: .warning,
        controls: [
            .init(
                id: "trait conditional product dependency conditioned",
                source: "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Glob\")], targets: ["
                    + ".target(name: \"Owner Glob\", dependencies: [.product(name: \"Glob\", package: \"swift-glob\", "
                    + "condition: .when(traits: [\"Glob\"]))])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "trait conditional product dependency unconditional and platform conditions",
                source: "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Glob\")], targets: ["
                    + ".target(name: \"Owner Glob\", dependencies: [.product(name: \"Glob\", package: \"swift-glob\"), "
                    + ".product(name: \"Darwin\", package: \"swift-darwin\", condition: .when(platforms: [.macOS]))])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "trait conditional product dependency outside manifest",
                source: "let dependency = Target.Dependency.product(name: \"Glob\", package: \"swift-glob\", "
                    + "condition: .when(traits: [\"Glob\"]))",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.manifestGraphObservation(
                source,
                severity: severity,
                identifier: "trait conditional product dependency"
            ) { graph in
                graph.targets.flatMap { target in
                    target.edges.filter { edge in
                        guard case .product = edge.reference else { return false }
                        return edge.gated
                    }.map { edge in
                        (
                            edge.position,
                            "[trait conditional product dependency]: while rule-codes/toolchain-issues#1 is open, no "
                                + "product dependency carries a trait condition. `\(target.name)` takes it under "
                                + edge.traits.map { "`\($0)`" }.joined(separator: ", ") + "; drop the condition and "
                                + "gate the target's source with `#if` that trait instead. SwiftPM cannot resolve a "
                                + "package that the graph reaches with two trait sets when a trait gates a dependency."
                        )
                    }
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `markdown file` = Lint.Rule(
        id: "markdown file",
        default: .warning,
        controls: [
            .init(
                id: "markdown file readme only",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                documents: ["README.md"]
            ),
            .init(
                id: "markdown file others",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(4),
                documents: ["README.md", "Docs/Diagnostics.md", "CLAUDE.md", "CHANGELOG.md", "Sources/Core/README.md"]
            ),
            .init(
                id: "markdown file admitted",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                documents: [
                    "README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", "NOTICE.md", "Sources/Core/Core.docc/Core.md",
                    "Tests/Core Tests/Fixtures/valid/MANIFEST.md", "example-app/README.md",
                    "example-app/Tests/App Tests/Fixtures/page.md",
                ],
                packages: ["example-app"]
            ),
            .init(
                id: "markdown file nested package",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(2),
                documents: ["README.md", "example-app/README.md", "example-app/Notes.md", "example-film/README.md"],
                packages: ["example-app"]
            ),
            .init(
                id: "markdown file source",
                source: "struct Value {}",
                path: "Sources/Core/Value.swift",
                expectation: .clean,
                applicability: .inapplicable,
                documents: ["Docs/Diagnostics.md"]
            ),
            .init(
                id: "markdown file nested manifest",
                source: "let package = Package(name: \"Runner\")",
                path: "Runner/Package.swift",
                expectation: .clean,
                applicability: .inapplicable,
                documents: ["Runner/Notes.md"]
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings = Rule_Model::Rule.Markdown.stray(source.index.documents, packages: source.index.packages).map { document in
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: 1,
                        column: 1
                    ),
                    severity: severity,
                    identifier: "markdown file",
                    message: Rule_Model::Rule.Markdown.message(document)
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

extension Lint.Rule {
    /// The observation of a rule that reads one package manifest's graph: inapplicable outside a manifest, and
    /// unmeasured where the graph meets a shape it cannot read. `findings` gives each finding's position and message.
    package static func manifestGraphObservation(
        _ source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        findings: (Manifest.Graph) -> [(position: AbsolutePosition, message: Swift::String)]?
    ) -> Lint.Rule.Observation {
        guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description)
        else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        let graph = Manifest.Graph(tree: source.tree)
        let coverage: Lint.Rule.Coverage =
            graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
        guard let found = findings(graph) else {
            return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
        }
        let records = found.map { finding in
            let location = source.converter.location(for: finding.position)
            return Diagnostic.Record(
                location: Source.Location(
                    fileID: source.file.name.id,
                    filePath: source.file.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: identifier,
                message: finding.message
            )
        }
        return Lint.Rule.Observation(findings: records, coverage: coverage)
    }
}

extension Lint.Rule {

    public static let `target import edge` = Lint.Rule(
        id: "target import edge",

        default: .warning,
        controls: [
            .init(
                id: "target import edge absent materialized sources",
                source: """
                    import PackageDescription

                    let package = Package(
                        name: "Fixture",
                        targets: [.target(name: "Fixture")]
                    )
                    """,
                path: "/Controls/TargetImportEdge/Package.swift",
                expectation: .clean
            )
        ],
        observe: Lint.Rule.measured { source, severity in
            packageTargetImportEdgeFindings(source: source, severity: severity)
        }
    )
}

package let packageTargetImportEdgeToolchainModules: Swift::Set<Swift::String> = [
    "Swift", "Testing", "XCTest", "Foundation", "FoundationEssentials",
    "Dispatch", "os", "Darwin", "Glibc", "Musl", "Bionic", "WinSDK", "Android",
    "Observation", "Synchronization", "Builtin", "CRT", "ucrt",
    "SwiftShims", "DistributedActors", "Distributed", "RegexBuilder",
    "StringProcessing", "CoreFoundation", "ObjectiveC", "simd", "Accelerate",
    "FoundationNetworking", "FoundationXML", "FoundationInternationalization",
    "SwiftUI", "AppKit", "UIKit", "WebKit", "Network", "Security", "CryptoKit",
    "CoreGraphics", "CoreImage", "ImageIO", "UniformTypeIdentifiers", "AVFoundation", "Combine",
    "CoreText", "QuartzCore", "CoreServices", "OSLog", "SystemConfiguration",
    "ScreenCaptureKit", "CoreVideo", "CoreMedia", "Metal", "MetalKit", "AVFAudio", "Speech",
    "Vision", "VisionKit", "Cocoa", "Quartz", "QuickLook", "PDFKit", "PhotosUI", "CoreData",
    "SwiftData", "CloudKit", "CoreLocation", "CoreSpotlight", "CoreTransferable", "Contacts",
    "AppIntents", "BackgroundTasks", "FoundationModels", "JavaScriptCore", "MetricKit",
    "ServiceManagement", "StoreKit", "TabularData", "TipKit", "UserNotifications",
]

package func packageTargetImportEdgeNormalize(_ name: Swift::String) -> Swift::String {
    var out = ""
    out.reserveCapacity(name.count)
    for character in name {
        out.append(character == " " || character == "-" ? "_" : character)
    }
    return out
}

package func packageTargetImportEdgeFindings(
    source: borrowing Lint.Source.Parsed,
    severity: Diagnostic.Severity
) -> [Diagnostic.Record] {

    let runPath = Swift::String(describing: source.path)
    guard runPath == "Package.swift" || runPath.hasSuffix("/Package.swift") else { return [] }

    let filePath = source.file.name.path
    guard filePath.hasSuffix("/Package.swift") else { return [] }
    let root = Swift::String(filePath.dropLast("/Package.swift".count))
    guard Lint.Scope.File.isDirectory(root) else { return [] }

    let visitor = PackageTargetImportEdgeManifestVisitor()
    visitor.walk(source.tree)
    let manifest = visitor.manifest

    var dependencyManifestPaths: [Swift::String] = []
    var resolvedCount = 0
    for relative in manifest.pathDependencies {
        let candidate = root + "/" + relative + "/Package.swift"
        if Lint.Scope.File.isFile(candidate) {
            dependencyManifestPaths.append(candidate)
            resolvedCount += 1
        }
    }
    for url in manifest.urlDependencies {
        var trimmed = url
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        let parts = trimmed.split(separator: "/").map(Swift::String.init)
        let tail = parts.suffix(2)
        guard tail.count == 2, let organization = tail.first, var name = tail.last else { continue }
        if name.hasSuffix(".git") { name = Swift::String(name.dropLast(4)) }
        let candidate = root + "/../../" + organization + "/" + name + "/Package.swift"
        if Lint.Scope.File.isFile(candidate) {
            dependencyManifestPaths.append(candidate)
            resolvedCount += 1
        }
    }
    let declaredCount = manifest.pathDependencies.count + manifest.urlDependencies.count

    let unresolvableDependencies = declaredCount > resolvedCount

    var dependencyProducts: [Swift::String: Swift::Set<Swift::String>] = [:]
    for manifestPath in dependencyManifestPaths {
        guard let text = Lint.Scope.File.text(at: manifestPath) else { continue }
        let tree = Parser.parse(source: text)
        let dependencyVisitor = PackageTargetImportEdgeManifestVisitor()
        dependencyVisitor.walk(tree)
        for (product, members) in dependencyVisitor.manifest.products {
            dependencyProducts[product, default: []].formUnion(members)
        }
    }

    let samePackageTargets = Swift::Set(manifest.targets.map(\.name))
    var records: [Diagnostic.Record] = []

    for target in manifest.targets {
        let sourceDirectory: Swift::String
        if let explicit = target.explicitPath {
            sourceDirectory = root + "/" + explicit
        } else {
            let base = target.kind == .testTarget ? "Tests" : "Sources"
            sourceDirectory = root + "/" + base + "/" + target.name
        }
        guard Lint.Scope.File.isDirectory(sourceDirectory) else { continue }

        var allowed: Swift::Set<Swift::String> = [packageTargetImportEdgeNormalize(target.name)]
        for dependency in target.dependencies {
            switch dependency {
            case .target(let name):
                allowed.insert(packageTargetImportEdgeNormalize(name))

            case .product(let name):
                if let members = dependencyProducts[name] {
                    allowed.formUnion(members)
                } else {

                    allowed.insert(packageTargetImportEdgeNormalize(name))
                }

            case .byName(let name):
                if samePackageTargets.contains(name) {
                    allowed.insert(packageTargetImportEdgeNormalize(name))
                } else {
                    if let members = dependencyProducts[name] {
                        allowed.formUnion(members)
                    }
                    allowed.insert(packageTargetImportEdgeNormalize(name))
                }
            }
        }

        var sightings: [Swift::String: (Swift::String, Swift::Int)] = [:]
        let sources: File.Directory
        do throws(File.Path.Error) {
            sources = try File.Directory(validating: sourceDirectory)
        } catch {
            continue
        }
        for swiftFile in Lint.Scope.File.sources(under: sources) {
            guard let text = Lint.Scope.File.text(at: swiftFile) else { continue }
            let tree = Parser.parse(source: text)
            let converter = SourceLocationConverter(fileName: swiftFile, tree: tree)
            let importVisitor = PackageTargetImportEdgeImportVisitor(converter: converter)
            importVisitor.walk(tree)
            let inside: File.Path?
            do throws(File.Path.Error) {
                inside = try File.Path(swiftFile).relative(to: try File.Path(root))
            } catch {
                inside = nil
            }
            let relative = inside?.string ?? swiftFile
            for (module, line) in importVisitor.imports where sightings[module] == nil {
                sightings[module] = (relative, line)
            }
        }

        for module in sightings.keys.sorted() {
            guard let (relative, line) = sightings[module] else { continue }
            if packageTargetImportEdgeToolchainModules.contains(module) { continue }
            if module.hasPrefix("_") { continue }
            if allowed.contains(module) { continue }
            if unresolvableDependencies { continue }
            let location = source.converter.location(for: target.namePosition)
            records.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "target import edge",
                    message: "[target import edge]: \(relative):\(line): target "
                        + "'\(target.name)' imports '\(module)' without a declared "
                        + "dependency edge ([TARGET-IMPORT-EDGE]: transitive-build "
                        + "riding is a scheduling race; declare the target/product "
                        + "dependency)"
                )
            )
        }
    }
    return records
}

extension Lint.Rule {
    /// This rule for a repository that is not public: such a repository grants no licence, so it holds no licence
    /// file and the rule reads nothing there (rule-codes/rule#47). Its id, severity, suppression and repair are its
    /// own; its one control is the private repository with no licence file.
    internal func unpublished(control: Lint.Rule.Control.ID) -> Lint.Rule {
        Lint.Rule(
            id: id,
            default: severity.default,
            suppression: suppression,
            controls: [
                .init(
                    id: control,
                    source: "let package = Package(name: \"Fixture\")",
                    path: "Package.swift",
                    expectation: .clean,
                    applicability: .inapplicable,
                    license: .absent
                )
            ],
            observe: { _, _ in
                Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            },
            repair: repair
        )
    }
}

extension Lint.Rule {
    /// The rule for a repository that is public (`public`) or not: one whose `.github/metadata.yaml` states
    /// `visibility: private` holds no licence file, and the rule reads nothing there (rule-codes/rule#47).
    public static func `agpl license`(public published: Swift::Bool) -> Lint.Rule {
        guard !published else { return .`agpl license` }
        return Lint.Rule.`agpl license`.unpublished(control: "agpl license private repository")
    }

    public static let `agpl license` = Lint.Rule(
        id: "agpl license",
        default: .warning,
        controls: [
            .init(
                id: "agpl license agpl text",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("GNU AFFERO GENERAL PUBLIC LICENSE\nVersion 3, 19 November 2007\n\n" + agpl)
            ),
            .init(
                id: "agpl license reflowed markdown text",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("# GNU Affero General Public License\n\n**" + agpl.split(separator: "\n").joined(separator: " ") + "**")
            ),
            .init(
                id: "agpl license truncated agpl terms",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text(Swift::String(agpl.dropLast(200)))
            ),
            .init(
                id: "agpl license missing file",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .absent
            ),
            .init(
                id: "agpl license other license",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("MIT License\n\nPermission is hereby granted, free of charge, to any person obtaining a copy")
            ),
            .init(
                id: "agpl license apache with own holder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("Apache License\nVersion 2.0, January 2004\n\nCopyright 2025 Coen ten Thije Boonkkamp")
            ),
            .init(
                id: "agpl license upstream holder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
            ),
            .init(
                id: "agpl license upstream holder without (c)",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("Apache License\nVersion 2.0, January 2004\n\nCopyright 2022 The SwiftASN1 Project")
            ),
            .init(
                id: "agpl license own holder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("MIT License\n\nCopyright (c) 2026 Swift Institute\n\nPermission is hereby granted")
            ),
            .init(
                id: "agpl license license author",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("GNU Affero General Public License\n\n_Copyright © 2007 Free Software Foundation, Inc._")
            ),
            .init(
                id: "agpl license unread",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "agpl license nested manifest",
                source: "let package = Package(name: \"Runner\")",
                path: "Runner/Package.swift",
                expectation: .clean,
                applicability: .inapplicable,
                license: .absent
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying), source.index.license != .unread
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings: [Diagnostic.Record]
            switch source.index.license {
            case .text(let text) where manifestLicenseNormalized(text).contains(manifestLicenseCanonical):
                findings = []

            case .text(let text) where manifestLicenseNamesUpstreamHolder(text):
                findings = []

            case .unread, .absent, .text:
                findings = [
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.file.name.id,
                            filePath: source.file.name.path,
                            line: 1,
                            column: 1
                        ),
                        severity: severity,
                        identifier: "agpl license",
                        message: manifestLicenseMessage(source.index.license)
                    )
                ]
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

internal func manifestIsRootPackageManifest(_ path: Swift::String) -> Swift::Bool {
    path.split(separator: "/").filter { $0 != "." } == ["Package.swift"]
}

package let manifestLicenseOwnHolders: [Swift::String] = [
    "coen ten thije boonkkamp",
    "swift institute",
    "the swift institute",
    "free software foundation",
]

package func manifestLicenseNamesUpstreamHolder(_ text: Swift::String) -> Swift::Bool {
    text.split(separator: "\n").contains { line in
        var rest = Swift::Substring(manifestLicenseNormalized(Swift::String(line)))
        guard rest.hasPrefix("copyright ") else { return false }
        rest = rest.dropFirst("copyright ".count)
        if rest.hasPrefix("(c) ") {
            rest = rest.dropFirst(4)
        } else if rest.hasPrefix("© ") {
            rest = rest.dropFirst(2)
        } else if rest.first?.isNumber != true {
            return false
        }
        let holder = rest.drop { $0.isNumber || $0 == "-" || $0 == "," || $0 == " " }
        guard holder.first?.isLetter == true else { return false }
        return !manifestLicenseOwnHolders.contains { holder.hasPrefix($0) }
    }
}

internal func manifestLicenseMessage(_ license: Lint.Source.Index.License) -> Swift::String {
    let found: Swift::String
    switch license {
    case .absent, .unread:
        found = "the package has no LICENSE.md or LICENSE file at its root"

    case .text:
        found = "the root LICENSE does not carry the complete GNU Affero General Public License 3.0 terms"
    }
    return "[agpl license]: every package is licensed under the GNU Affero General Public License 3.0; " + found
        + ". Use the full text of the licence (sections 0 to 17); a package that keeps an upstream holder's licence "
        + "names that holder in a `Copyright (c) <year> <holder>` line."
}

package func manifestLicenseNormalized(_ text: Swift::String) -> Swift::String {
    var result = ""
    var pendingSpace = false
    for character in text.lowercased() {
        if character.isWhitespace || character == "*" || character == "_" || character == "#" {
            pendingSpace = !result.isEmpty
        } else {
            if pendingSpace { result.append(" ") }
            pendingSpace = false
            result.append(character)
        }
    }
    return result
}

package let manifestLicenseCanonical: Swift::String = manifestLicenseNormalized(agpl)

package func manifestLicenseIsUpstream(_ license: Lint.Source.Index.License) -> Swift::Bool {
    guard case .text(let text) = license else { return false }
    return !manifestLicenseNormalized(text).contains(manifestLicenseCanonical)
        && manifestLicenseNamesUpstreamHolder(text)
}

extension Lint.Rule {
    public static let `canonical settings tail` = Lint.Rule(
        id: "canonical settings tail",
        default: .warning,
        controls: [
            .init(
                id: "canonical settings tail canonical",
                source: "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "canonical settings tail missing",
                source: "let package = Package(name: \"Fixture\")\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "canonical settings tail drifted",
                source: "let package = Package(name: \"Fixture\")\n\n"
                    + "for target in package.targets {\n"
                    + "    target.swiftSettings = [.strictMemorySafety()]\n"
                    + "}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .measured,
                    applicability: .inapplicable
                )
            }
            let text = source.tree.description
            let tail = text.range(of: manifestCanonicalSettingsTailHead).map { Swift::String(text[$0.lowerBound...]) }
            guard manifestCanonicalSettingsTailNormalized(tail) != manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured)
            }
            let line =
                text.range(of: manifestCanonicalSettingsTailHead)
                .map { text[..<$0.lowerBound].count(where: { $0 == "\n" }) + 1 } ?? 1
            let reason =
                tail == nil
                ? "the manifest must end with the canonical settings tail"
                : "the settings tail differs from the canonical shape"
            return Lint.Rule.Observation(
                findings: [
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.file.name.id,
                            filePath: source.file.name.path,
                            line: Text.Line.Number(UInt(line)),
                            column: Text.Line.Column(_unchecked: Cardinal(UInt(1)))
                        ),
                        severity: severity,
                        identifier: "canonical settings tail",
                        message: "[canonical settings tail] [PACKAGE-SETTINGS-TAIL]: \(reason); "
                            + "this rule's repair rewrites it to the canonical shape."
                    )
                ],
                coverage: .measured
            )
        },
        repair: { source in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else { return .unchanged }
            let text = source.tree.description
            let tail = text.range(of: manifestCanonicalSettingsTailHead).map { Swift::String(text[$0.lowerBound...]) }
            return
                if manifestCanonicalSettingsTailNormalized(tail)
                == manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
            {
                .unchanged
            } else if let tail, let dropped = manifestCanonicalSettingsTailDropped(tail) {
                .refused(.ambiguousRepair("the tail holds \(dropped), which the canonical tail drops; it can change what the package's code is"))
            } else if let contents = manifestCanonicalSettingsTailRewrite(text) {
                .edits([.rewrite(path: source.path, contents: contents)])
            } else {
                .refused(.ambiguousRepair("code follows the settings loop, or the loop is unbalanced"))
            }
        }
    )
}

@usableFromInline
internal let manifestCanonicalSettingsTailHead: Swift::String = "for target in package.targets"

@usableFromInline
internal let manifestCanonicalSettingsTail: Swift::String = """
    for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
        target.swiftSettings = (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
    }

    """

internal func manifestCanonicalSettingsTailNormalized(_ text: Swift::String?) -> Swift::String? {
    text.map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}

internal func manifestCanonicalSettingsTailRewrite(_ text: Swift::String) -> Swift::String? {
    guard let head = text.range(of: manifestCanonicalSettingsTailHead) else {
        return Swift::String(text.reversed().drop(while: \.isWhitespace).reversed())
            + "\n\n" + manifestCanonicalSettingsTail
    }
    var depth = 0
    for index in text[head.lowerBound...].indices {
        switch text[index] {
        case "{":
            depth += 1

        case "}":
            depth -= 1
            if depth == 0 {
                return text[text.index(after: index)...].allSatisfy(\.isWhitespace)
                    ? Swift::String(text[..<head.lowerBound]) + manifestCanonicalSettingsTail
                    : nil
            }

        default:
            break
        }
    }
    return nil
}

/// The first setting of `tail` that the canonical tail drops and that the package's code may need: anything but an
/// upcoming feature, strict memory safety or the treatment of warnings. A `.define` that a source reads under `#if`
/// decides which declarations exist, so taking it away can remove a conformance that only another package uses
/// (rule-codes/tagged lost `AtomicRepresentable` so). An experimental feature admits syntax the code may use, so
/// taking it away breaks the build (rule-codes/memory lost `RawLayout` so); which targets need it is not the
/// repair's to decide.
internal func manifestCanonicalSettingsTailDropped(_ tail: Swift::String) -> Swift::String? {
    let canonical = manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail) ?? ""
    let harmless = [".enableUpcomingFeature(", ".strictMemorySafety(", ".treatAllWarnings("]
    var rest = Swift::Substring(tail)
    while let start = rest.range(of: "\n") {
        rest = rest[start.upperBound...]
        let line = rest.prefix { $0 != "\n" }.trimmingPrefix(while: \.isWhitespace)
        guard line.hasPrefix("."), !harmless.contains(where: { line.hasPrefix($0) }) else { continue }
        let setting = Swift::String(line.reversed().drop { $0 == "," || $0.isWhitespace }.reversed())
        guard !canonical.contains(manifestCanonicalSettingsTailNormalized(setting) ?? setting) else { continue }
        return "`\(setting)`"
    }
    return nil
}

extension Lint.Rule {
    /// I6: a library package holds library targets and their tests, plus only a C target named `… Shims`, a dynamic
    /// library product where the mechanism needs one, and an executable target as a test fixture that no product
    /// vends. A library package is one with a primary product, a library named for the package. A product's leaf, a
    /// package that names its root by `path: ".."`, is not a library package: its server or command is its
    /// purpose. Not judged here: whether the README gives the reason for a dynamic product, and whether a `… Shims`
    /// target holds logic.
    public static let `target kind` = Lint.Rule(
        id: "target kind",
        default: .warning,
        controls: [
            .init(
                id: "target kind c target not named shims",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\", dependencies: [\"COwner\"]), "
                    + ".target(name: \"COwner\", publicHeadersPath: \"include\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target kind dynamic library product",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target kind vended executable",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                    + ".target(name: \"Owner\"), .executableTarget(name: \"Owner Tool\", dependencies: [\"Owner\"])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target kind shims and a fixture executable",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\", dependencies: [\"Owner Shims\"]), "
                    + ".target(name: \"Owner Shims\", publicHeadersPath: \"include\"), "
                    + ".executableTarget(name: \"Owner Fixture\"), "
                    + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Fixture\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "target kind tool package",
                source: "let package = Package(name: \"owner-tool\", products: ["
                    + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                    + ".executableTarget(name: \"Owner Tool\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "target kind product leaf",
                source: "let package = Package(name: \"census-server\", products: ["
                    + ".library(name: \"Census Server\", targets: [\"Census Server\"]), "
                    + ".executable(name: \"census\", targets: [\"census-server\"])], dependencies: ["
                    + ".package(name: \"census\", path: \"..\")], targets: [.target(name: \"Census Server\"), "
                    + ".executableTarget(name: \"census-server\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "target kind outside manifest",
                source: "let product = Product.library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let root = Lint.Scope.File.root(of: source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "target kind") { graph in
                guard graph.primaryProduct != nil, !graph.dependencies.contains(where: { $0.path == ".." }) else {
                    return nil
                }
                return manifestTargetKindFindings(graph) { target in
                    guard let root else { return false }
                    return Lint.Scope.File.isDirectory(root + "/" + target.directory + "/include")
                }
            }
        }
    )
}

internal let manifestTargetKindStatement: Swift::String =
    "[target kind] [I6]: a library package holds library targets and their tests, plus only a C target named "
    + "`… Shims` with no logic, a dynamic library product where the mechanism needs one, and an executable target "
    + "as a test fixture that no product vends."

/// The findings of `target kind` in `graph`, a library package. `headers` tells whether a target's folder on disk
/// holds an `include` folder.
internal func manifestTargetKindFindings(
    _ graph: Manifest.Graph,
    headers: (Manifest.Graph.Target) -> Swift::Bool
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for target in graph.targets where target.kind != .test && (target.c || (target.kind == .regular && headers(target))) {
        guard !target.name.hasSuffix(" Shims") else { continue }
        findings.append(
            (
                target.position,
                manifestTargetKindStatement + " `\(target.name)` is a C target; name it `… Shims` and keep logic "
                    + "out of it, or move the C code into a package of its own."
            )
        )
    }
    for product in graph.products where product.dynamic {
        findings.append(
            (
                product.position,
                manifestTargetKindStatement + " `\(product.name)` is a dynamic library. Where the mechanism needs "
                    + "one, state the reason among the README's laws and suppress this finding with it; otherwise "
                    + "drop `type: .dynamic`."
            )
        )
    }
    for product in graph.executables {
        findings.append(
            (
                product.position,
                manifestTargetKindStatement + " The product `\(product.name)` vends an executable; a tool people "
                    + "run is its own package. Keep a fixture executable without a product."
            )
        )
    }
    return findings
}

extension Lint.Rule {
    /// I5: `<Thing> Test Support` depends on its own package's targets and on other packages' Test Support products
    /// only, and only test targets depend on a Test Support target or product.
    public static let `test support dependency` = Lint.Rule(
        id: "test support dependency",
        default: .warning,
        controls: [
            .init(
                id: "test support dependency on a library product",
                source: "let package = Package(name: \"swift-owner\", targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Test Support\", dependencies: [.target(name: \"Owner\"), "
                    + ".product(name: \"Glob\", package: \"swift-glob\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test support dependency on own targets and other test support",
                source: "let package = Package(name: \"swift-owner\", targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Test Support\", dependencies: [\"Owner\", "
                    + ".product(name: \"Glob Test Support\", package: \"swift-glob\")]), "
                    + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Test Support\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "test support dependency of a library target",
                source: "let package = Package(name: \"swift-owner\", targets: ["
                    + ".target(name: \"Owner\", dependencies: [.product(name: \"Glob Test Support\", "
                    + "package: \"swift-glob\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test support dependency outside manifest",
                source: "let dependency = Target.Dependency.product(name: \"Glob Test Support\", package: \"swift-glob\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "test support dependency") {
                manifestTestSupportDependencyFindings($0)
            }
        }
    )
}

internal let manifestTestSupportDependencyStatement: Swift::String =
    "[test support dependency] [I5]: `<Thing> Test Support` depends on its own package's targets and on other "
    + "packages' Test Support products only, and only test targets depend on it."

internal func manifestIsTestSupport(_ name: Swift::String) -> Swift::Bool {
    name == "Test Support" || name.hasSuffix(" Test Support")
}

internal func manifestTestSupportDependencyFindings(
    _ graph: Manifest.Graph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for target in graph.targets where target.kind != .test {
        let support = manifestIsTestSupport(target.name)
        for edge in target.edges {
            switch edge.reference {
            case .target(let name):
                guard !support, manifestIsTestSupport(name) else { continue }
                findings.append(
                    (
                        edge.position,
                        manifestTestSupportDependencyStatement
                            + " `\(target.name)` is not a test target and depends on `\(name)`; move what it needs "
                            + "into a library target, or the dependency into a test target."
                    )
                )

            case .product(let name, let package):
                if support, !manifestIsTestSupport(name) {
                    findings.append(
                        (
                            edge.position,
                            manifestTestSupportDependencyStatement
                                + " `\(target.name)` depends on `\(name)` of `\(package)`, which is not a Test "
                                + "Support product; take what it needs through `\(package)`'s Test Support, or "
                                + "leave it to the tests."
                        )
                    )
                } else if !support, manifestIsTestSupport(name) {
                    findings.append(
                        (
                            edge.position,
                            manifestTestSupportDependencyStatement
                                + " `\(target.name)` is not a test target and depends on `\(name)` of `\(package)`; "
                                + "shipped code that links Test Support ships invented data."
                        )
                    )
                }
            }
        }
    }
    return findings
}

extension Lint.Rule {
    /// I7, the consumer's half: each consumer names the traits it uses. A product whose target's source is wholly
    /// inside `#if <Trait>` is an empty module without that trait, so a manifest that takes the product names the
    /// trait where it declares the package. The dependency is read from its sibling checkout `../<identity>` or,
    /// failing that, from `.build/checkouts/<identity>`: every dependency is the head of `main`, and a resolved copy
    /// can be days behind it. A local dependency is read from its `path:`. A dependency that is not on disk is not
    /// judged.
    public static let `unnamed product trait` = Lint.Rule(
        id: "unnamed product trait",
        default: .warning,
        controls: [
            .init(
                id: "unnamed product trait without dependency checkouts",
                source: "let package = Package(name: \"owner\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/http-router\", branch: \"main\")], targets: ["
                    + ".target(name: \"Owner\", dependencies: ["
                    + ".product(name: \"HTTP Router Reply\", package: \"http-router\")])])",
                path: "Package.swift",
                expectation: .clean
            )
        ],
        observe: { source, severity in
            let root = manifestPackageRoot(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "unnamed product trait") {
                graph in
                guard let root else { return [] }
                return manifestUnnamedProductTraitFindings(graph, root: root)
            }
        }
    )
}

/// The traits of the package at `checkout` that gate every file of `target` there: the identifiers every gated file's
/// `#if` names, kept when the package declares them as traits. Empty when a file has content outside an `#if`, when
/// the target has no content, or when the folder cannot be read.
internal func manifestTargetTraitGate(
    of target: Manifest.Graph.Target,
    in graph: Manifest.Graph,
    checkout: Swift::String
) -> Swift::Set<Swift::String> {
    let directory: File.Directory
    do { directory = try File.Directory(validating: checkout + "/" + target.directory) } catch { return [] }
    var gates: Swift::Set<Swift::String>?
    for path in Lint.Scope.File.sources(under: directory) {
        guard let text = Lint.Scope.File.text(at: Swift::String(path.map { $0 == "\\" ? "/" : $0 })) else { return [] }
        switch Manifest.Facts.Gate(statements: Parser.parse(source: text).statements) {
        case .gated(let identifiers): gates = (gates ?? identifiers).intersection(identifiers)
        case .none: continue
        case .open: return []
        }
    }
    return (gates ?? []).intersection(graph.traits)
}

internal func manifestUnnamedProductTraitFindings(
    _ graph: Manifest.Graph,
    root: Swift::String
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for dependency in graph.dependencies {
        let checkouts =
            dependency.path.map { [root + "/" + $0] }
            ?? [root + "/../" + dependency.identity, root + "/.build/checkouts/" + dependency.identity]
        guard let checkout = checkouts.first(where: { Lint.Scope.File.isFile($0 + "/Package.swift") }),
            let upstream = ManifestPackageSources.graph(root: checkout)
        else { continue }
        var judged: Swift::Set<Swift::String> = []
        for target in graph.targets {
            for edge in target.edges {
                guard case .product(let product, let package) = edge.reference,
                    package.lowercased() == dependency.identity || package.lowercased() == dependency.name,
                    judged.insert(product).inserted,
                    let declared = upstream.products.first(where: { $0.name == product })
                else { continue }
                for name in declared.targets {
                    guard let owner = upstream.target(named: name) else { continue }
                    let gate = manifestTargetTraitGate(of: owner, in: upstream, checkout: checkout)
                    guard !gate.isEmpty, gate.isDisjoint(with: dependency.requested) else { continue }
                    let traits = gate.sorted().map { "`\($0)`" }.joined(separator: " or ")
                    findings.append(
                        (
                            edge.position,
                            "[unnamed product trait] [I7]: each consumer names the traits it uses: a manifest that "
                                + "takes a product whose target's source is wholly behind a trait names that trait "
                                + "where it declares the package. `\(target.name)` takes `\(product)` of "
                                + "`\(dependency.identity)`, whose target `\(name)` is behind the trait \(traits), and "
                                + "the declaration of `\(dependency.identity)` does not name it: without the trait "
                                + "the module is empty, and its names are not found."
                        )
                    )
                    break
                }
            }
        }
    }
    return findings
}

extension Lint.Rule {
    /// A `.package(...)` dependency that no target uses: no target's `.product(..., package:)` and no plugin names it.
    /// SwiftPM still reads it in every consumer's graph, and when it asks for a trait that gates a dependency a
    /// consumer can stop resolving (rule-codes/toolchain-issues#51). A nested package (a leaf), which nothing depends
    /// on, may declare a package only to unify its traits (rule-codes/toolchain-issues#1), and is not judged.
    public static let `unused package dependency` = Lint.Rule(
        id: "unused package dependency",
        default: .warning,
        controls: [
            .init(
                id: "unused package dependency asking for a trait",
                source: "let package = Package(name: \"performer\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\", traits: [\"Affine\"]), "
                    + ".package(url: \"https://github.com/rule-codes/motion\", branch: \"main\")], targets: ["
                    + ".target(name: \"Performer\", dependencies: [.product(name: \"Motion\", package: \"motion\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unused package dependency used by a test target",
                source: "let package = Package(name: \"performer\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/sqlite.git\", branch: \"main\")], targets: ["
                    + ".target(name: \"Performer\"), .testTarget(name: \"Performer Tests\", dependencies: ["
                    + "\"Performer\", .product(name: \"SQLite\", package: \"sqlite\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "unused package dependency in a nested package",
                source: "let package = Package(name: \"owner-app\", dependencies: ["
                    + ".package(name: \"owner\", path: \"..\"), "
                    + ".package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\", traits: [\"Affine\"])], "
                    + "targets: [.target(name: \"Owner App\", dependencies: [.product(name: \"Owner\", package: \"owner\")])])",
                path: "owner-app/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "unused package dependency outside manifest",
                source: "let dependency = Package.Dependency.package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let nested = !manifestIsRootManifest(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "unused package dependency") {
                nested ? nil : manifestUnusedPackageDependencyFindings($0)
            }
        }
    )
}

internal func manifestUnusedPackageDependencyFindings(
    _ graph: Manifest.Graph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var used = graph.pluginPackages
    for target in graph.targets {
        for edge in target.edges {
            if case .product(_, let package) = edge.reference { used.insert(package.lowercased()) }
        }
    }
    return graph.dependencies.filter { dependency in
        !used.contains(dependency.identity) && !(dependency.name.map(used.contains) ?? false)
    }.map { dependency in
        (
            dependency.position,
            "[unused package dependency]: a package dependency that no target uses is removed. No target or plugin "
                + "of this package names `\(dependency.identity)`, yet SwiftPM reads it in every consumer's graph"
                + (dependency.traits
                    ? ", and the traits it asks for can stop a consumer from resolving (rule-codes/toolchain-issues#51)."
                    : ".")
                + " Remove the declaration."
        )
    }
}

extension Lint.Rule {
    public static let `upward layer edge` = Lint.Rule.`upward layer edge`(in: nil)

    /// A package depends on its own layer and the layers below it. The package's layer is the one `repository` states;
    /// each dependency's is the one the dependency states with `layer:` in its own `.github/metadata.yaml`, read from
    /// its checkout under `.build/checkouts/<identity>` or, failing that, its sibling checkout `../<identity>`. A
    /// dependency that states no layer (a package outside rule-codes, or one not checked out) is not judged.
    public static func `upward layer edge`(in repository: Rule_Model::Rule.Repository.Coordinate?) -> Lint.Rule {
        Lint.Rule(
            id: "upward layer edge",
            default: .warning,
            controls: [
                .init(
                    id: "upward layer edge without dependency checkouts",
                    source: "let package = Package(name: \"owner\", dependencies: ["
                        + ".package(url: \"https://github.com/rule-codes/json\", branch: \"main\")])",
                    path: "Package.swift",
                    expectation: .clean,
                    applicability: manifestUpwardLayerEdgeApplicability(repository)
                )
            ],
            observe: { source, severity in
                guard let layer = repository?.layer, layer != .control, manifestIsRootManifest(source) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let root = manifestPackageRoot(source)
                return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "upward layer edge") {
                    graph in
                    guard let root else { return [] }
                    return manifestUpwardLayerEdgeFindings(graph, layer: layer, root: root)
                }
            }
        )
    }
}

private func manifestUpwardLayerEdgeApplicability(
    _ repository: Rule_Model::Rule.Repository.Coordinate?
) -> Lint.Rule.Observation.Applicability {
    guard let layer = repository?.layer, layer != .control else { return .inapplicable }
    return .applicable
}

/// The folder that holds the manifest `source`: its absolute root, or the working directory when the linter reads it
/// as `./Package.swift`.
internal func manifestPackageRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    if let root = Lint.Scope.File.root(of: source) { return root }
    let file = Swift::String(source.file.name.path.map { $0 == "\\" ? "/" : $0 })
    let relative = ManifestPackageSources.relative(source)
    guard !relative.isEmpty, file == "./" + relative else { return nil }
    return "."
}

/// The layer the package `identity` states in its own metadata, read from its checkout beside the package at `root`.
internal func manifestStatedLayer(of identity: Swift::String, root: Swift::String) -> Rule_Model::Rule.Layer? {
    for checkout in [root + "/.build/checkouts/" + identity, root + "/../" + identity]
    where Lint.Scope.File.isFile(checkout + "/" + Rule_Model::Rule.Repository.Policy.Deviation.path) {
        return Rule_Model::Rule.Layer(name: Rule_Model::Rule.Repository.Policy.Deviation.read(root: checkout).layer)
    }
    return nil
}

/// A layer's rank for the direction of an edge. Atoms and molecules are one layer, so an edge between them, in either
/// direction, is an edge within one layer.
internal func manifestLayerRank(_ layer: Rule_Model::Rule.Layer) -> Swift::Int {
    layer == .molecules ? Rule_Model::Rule.Layer.atoms.rawValue : layer.rawValue
}

private func manifestLayerName(_ layer: Rule_Model::Rule.Layer) -> Swift::String {
    layer == .atoms || layer == .molecules ? "atoms and molecules" : layer.name
}

internal func manifestUpwardLayerEdgeFindings(
    _ graph: Manifest.Graph,
    layer: Rule_Model::Rule.Layer,
    root: Swift::String
) -> [(position: AbsolutePosition, message: Swift::String)] {
    graph.dependencies.compactMap { dependency in
        guard dependency.path == nil,
            let target = manifestStatedLayer(of: dependency.identity, root: root),
            target != .control,
            manifestLayerRank(target) > manifestLayerRank(layer)
        else { return nil }
        return (
            dependency.position,
            "[upward layer edge] [PACKAGE-LAYER-DIRECTION]: a package depends on its own layer and the layers below "
                + "it: atoms with molecules on atoms with molecules, standards on those and on standards, compositions "
                + "on every layer. A package of the \(manifestLayerName(layer)) layer must not depend on "
                + "`\(dependency.identity)`, which states the \(manifestLayerName(target)) layer in its "
                + "`.github/metadata.yaml`."
        )
    }
}
