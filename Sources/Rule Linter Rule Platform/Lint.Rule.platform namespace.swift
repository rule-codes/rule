#if Command
    public import Lint
    public import Lint_Place
    public import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform namespace` = Lint.Rule.`platform namespace`(in: .init())

        public static func `platform namespace`(in standing: Rule::Rule.Repository.Standing) -> Lint.Rule {
            let platform = standing.platform || standing.layer != nil
            return Lint.Rule(.`platform namespace`(platform: platform), default: .error) { source in
                guard !platform, !platformNamespaceIsPackageManifest(source.file.name.id) else { return nil }
                return PlatformNamespace.sites(in: source.tree)
            }
        }
    }

    internal let platformNamespaceRoots: Swift::Set<Swift::String> = ["POSIX", "Windows", "Darwin", "Linux"]

    private func platformNamespaceIsPackageManifest(_ path: Swift::String) -> Swift::Bool {
        guard let name = path.split(separator: "/").last else { return false }
        return name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift"))
    }
#endif
