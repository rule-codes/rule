#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform standard name` = Lint.Rule.`platform standard name`(in: nil, standing: .init())

        public static func `platform standard name`(
            in repository: Rule::Rule.Repository.Coordinate?,
            standing: Rule::Rule.Repository.Standing
        ) -> Lint.Rule {
            let standard = standing.layer == .standard
            var shims: Swift::Set<Swift::String> = ["swift_"]
            if let repository {
                shims.insert(Swift::String(repository.name.lowercased().filter { $0.isLetter || $0.isNumber }) + "_")
            }
            return Lint.Rule(.`platform standard name`(standard: standard)) { [shims] source in
                guard standard, platformIsLibrarySource(source.path.underlying) else { return nil }
                return PlatformStandardName.found(in: source.tree, shims: shims).map { found in
                    Lint.Rule.Site(found.node, case: "not of the standard", ["name": found.name])
                }
            }
        }
    }
#endif
