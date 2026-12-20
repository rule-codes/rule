public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `trait consistency` = Lint.Rule(
        id: "trait consistency",
        default: .warning,
        controls: [
            .init(
                id: "trait consistency every import guarded, dependency unconditional",
                source: manifestTraitConsistencyFixture(condition: ""),
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Owner/exports.swift": "#if Parser\n@_exported public import Parser\n#endif"]
            ),
            .init(
                id: "trait consistency every import guarded and conditioned",
                source: manifestTraitConsistencyFixture(condition: ", condition: .when(traits: [\"Parser\"])"),
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Owner/exports.swift": "#if Parser\n@_exported public import Parser\n#endif"]
            ),
            .init(
                id: "trait consistency one import unguarded",
                source: manifestTraitConsistencyFixture(condition: ""),
                path: "Package.swift",
                expectation: .clean,
                files: [
                    "Sources/Owner/exports.swift": "#if Parser\n@_exported public import Parser\n#endif",
                    "Sources/Owner/Owner.swift": "import Parser",
                ]
            ),
            .init(
                id: "trait consistency conditioned import under a trait-defined condition",
                source: "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Parser\")], "
                    + "dependencies: [.package(url: \"https://github.com/rule-codes/parser\", branch: \"main\")], "
                    + "targets: [.target(name: \"Owner\", dependencies: ["
                    + ".product(name: \"Parser\", package: \"swift-parser\", condition: .when(traits: [\"Parser\"]))], "
                    + "swiftSettings: [.define(\"OWNER_PARSER\", .when(traits: [\"Parser\"]))])])",
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Owner/Owner.swift": "#if OWNER_PARSER\nimport Parser\n#endif"]
            ),
            .init(
                id: "trait consistency conditioned import outside its guard",
                source: manifestTraitConsistencyFixture(condition: ", condition: .when(traits: [\"Parser\"])"),
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Owner/Owner.swift": "import Parser"]
            ),
            .init(
                id: "trait consistency guard of an undeclared identifier",
                source: manifestTraitConsistencyFixture(condition: ""),
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Owner/exports.swift": "#if DEBUG\nimport Parser\n#endif"]
            ),
            .init(
                id: "trait consistency outside manifest",
                source: "#if Parser\nimport Parser\n#endif",
                path: "Sources/Owner/exports.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let analysis = `Manifest Trait Consistency`(tree: source.tree, path: source.path.underlying, index: source.index)
            let findings = analysis.issues.map { issue in
                let location = source.converter.location(for: issue.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "trait consistency",
                    message: issue.message
                )
            }
            let coverage: Lint.Rule.Coverage =
                analysis.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        }
    )
}

internal func manifestTraitConsistencyFixture(condition: Swift::String) -> Swift::String {
    "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Parser\")], "
        + "dependencies: [.package(url: \"https://github.com/rule-codes/parser\", branch: \"main\")], "
        + "targets: [.target(name: \"Owner\", dependencies: ["
        + ".product(name: \"Parser\", package: \"swift-parser\"\(condition))])])"
}

internal struct `Manifest Trait Consistency` {
    private(set) var issues: [Issue] = []

    private(set) var unhandledSourceShape: Swift::String?

    init(tree: SourceFileSyntax, path: Swift::String, index: Lint.Source.Index) {
        let collector = `Manifest Trait Consistency Collector`(viewMode: .sourceAccurate)
        collector.walk(tree)
        unhandledSourceShape = collector.unhandledSourceShape
        let traits = collector.traits
        guard !traits.isEmpty else { return }
        let names = Swift::Set(traits.keys)
        let localTargets = Swift::Set(collector.targets.map(\.name))
        let directory = path.split(separator: "/").dropLast().joined(separator: "/")
        var enablers: [Swift::String: Swift::Set<Swift::String>] = [:]
        for name in names {
            for implied in Self.closure(of: name, in: traits) { enablers[implied, default: []].insert(name) }
        }
        var definers: [Swift::String: Swift::Set<Swift::String>] = [:]
        for (define, gates) in collector.defines {
            for trait in gates { definers[trait, default: []].insert(define) }
        }

        for target in collector.targets {
            let relative = (target.path ?? "\(target.defaultRoot)/\(target.name)")
                .split(separator: "/").filter { $0 != "." }.joined(separator: "/")
            let root = directory.isEmpty ? relative : directory + "/" + relative
            let imports = Swift::Dictionary(grouping: index.imports(under: .init(_unchecked: root)), by: \.import.module)
            for dependency in target.dependencies where !localTargets.contains(dependency.name) {
                let module = Swift::String(dependency.name.map { $0 == " " || $0 == "-" ? "_" : $0 })
                let uses = imports[module] ?? []
                guard !uses.isEmpty else { continue }
                guard let conditioned = dependency.traits else { continue }
                let allowedTraits = conditioned.reduce(into: Swift::Set<Swift::String>()) { $0.formUnion(enablers[$1] ?? []) }
                let allowedDefines = allowedTraits.reduce(into: Swift::Set<Swift::String>()) { $0.formUnion(definers[$1] ?? []) }
                let allowed = allowedTraits.union(allowedDefines)
                let guardNames = names.union(collector.defines.keys)
                for use in uses where !use.import.isGuarded(by: allowed, among: guardNames) {
                    issues.append(
                        Issue(
                            position: dependency.position,
                            message: "[trait consistency] [PACKAGE-TRAIT-GATED-IMPORT]: `\(dependency.name)` is "
                                + "conditioned on traits \(Self.list(conditioned)) in target `\(target.name)`, but "
                                + "`\(use.path.underlying):\(use.import.line)` imports `\(module)` outside a guard that implies "
                                + "one of them; with those traits off the import has no module to find."
                        )
                    )
                }
            }
        }
    }
}

extension `Manifest Trait Consistency` {
    private static func closure(of trait: Swift::String, in traits: [Swift::String: [Swift::String]]) -> Swift::Set<Swift::String> {
        var pending = [trait]
        var seen: Swift::Set<Swift::String> = []
        while let next = pending.popLast() {
            guard seen.insert(next).inserted else { continue }
            pending.append(contentsOf: traits[next] ?? [])
        }
        return seen
    }

    private static func list(_ traits: Swift::Set<Swift::String>) -> Swift::String {
        "[" + traits.sorted().map { "\"\($0)\"" }.joined(separator: ", ") + "]"
    }
}
