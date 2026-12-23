#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform one system` = Lint.Rule.`platform one system`(in: .init())

        public static func `platform one system`(in standing: Rule::Rule.Repository.Standing) -> Lint.Rule {
            let standard = standing.layer == .standard
            return Lint.Rule(.`platform one system`(standard: standard)) { source in
                guard standard, platformIsLibrarySource(source.path.underlying) else { return nil }
                return PlatformOneSystem.found(in: source.tree).map { found in
                    Lint.Rule.Site(found.node, case: "one system only", ["name": found.name, "condition": found.condition])
                }
            }
        }
    }

    internal func platformIsLibrarySource(_ path: Swift::String) -> Swift::Bool {
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        guard let name = components.last else { return false }
        if name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift")) { return false }
        return !components.contains { $0 == "Tests" || $0 == "Experiments" || $0 == "Examples" || $0.hasPrefix(".") }
    }
#endif
