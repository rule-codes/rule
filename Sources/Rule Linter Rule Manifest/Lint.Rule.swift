public import Lint
internal import Package
internal import Rule_Model
internal import SwiftSyntax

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
            let graph = ManifestGraph(tree: source.tree)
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
            let graph = ManifestGraph(tree: source.tree)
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
            let graph = ManifestGraph(tree: source.tree)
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
            let graph = ManifestGraph(tree: source.tree)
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
