#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax
    internal import Lint_Rule_Package
    internal import Package

    extension Lint.Rule {
        public static let `trait consistency` = Lint.Rule(
            .`trait consistency`,
            observe: { source, severity in
                guard isPackageManifest(source) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let analysis = `Manifest Trait Consistency`(tree: source.tree, path: source.path, index: source.index)
                let findings = analysis.issues.map { issue in
                    return source.record(
                        at: issue.position,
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

    internal struct `Manifest Trait Consistency` {
        private(set) var issues: [Issue] = []

        private(set) var unhandledSourceShape: Swift::String?

        init(tree: SourceFileSyntax, path: Path::Path, index: Lint.Source.Index) {
            let collector = `Manifest Trait Consistency Collector`(tree: tree)
            unhandledSourceShape = collector.unhandledSourceShape
            let traits = collector.traits
            guard !traits.isEmpty else { return }
            let names = Swift::Set(traits.keys)
            let localTargets = Swift::Set(collector.targets.map(\.name))
            let directory = path.portable.split(separator: "/").dropLast().joined(separator: "/")
            var enablers: [Swift::String: Swift::Set<Swift::String>] = [:]
            for name in names {
                for implied in Self.closure(of: name, in: traits) { enablers[implied, default: []].insert(name) }
            }
            var definers: [Swift::String: Swift::Set<Swift::String>] = [:]
            for (define, gates) in collector.defines {
                for trait in gates { definers[trait, default: []].insert(define) }
            }

            for target in collector.targets {
                let relative = (target.path?.portable ?? "\(target.defaultRoot)/\(target.name)")
                    .split(separator: "/").filter { $0 != "." }.joined(separator: "/")
                let root = directory.isEmpty ? relative : directory + "/" + relative
                let imports = Swift::Dictionary(grouping: index.imports(under: .init(_unchecked: root)), by: \.import.module)
                for dependency in target.dependencies where !localTargets.contains(dependency.name) {
                    let module = Package::Package.Module(of: dependency.name).name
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
                                message: Guidance.Rule<Lint.Place>.`trait consistency`.message(
                                    case: "unguarded import",
                                    [
                                        "dependency": dependency.name,
                                        "traits": Self.list(conditioned),
                                        "target": target.name,
                                        "path": use.path.portable,
                                        "line": "\(use.import.line)",
                                        "module": module,
                                    ]
                                )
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
#endif
