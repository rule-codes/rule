#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unchecked test` = Lint.Rule(.`unchecked test`) { source in
            if Manifest.isUpstream(source.index.license) { return [] }
            let components = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true)
            guard components.contains("Tests"), !components.contains("Fixtures"),
                !components.contains(where: { $0.hasPrefix(".") })
            else { return [] }
            let graph = ManifestPackageSources.of(source)?.graph
            let visitor = TestingUncheckedTestVisitor(
                declared: Swift::Set(graph?.traits ?? []),
                defaults: graph?.defaultTraits ?? []
            )
            return visitor.found(in: source.tree)
        }
    }

    extension Lint.Rule {
        public static let `untimed test` = Lint.Rule(.`untimed test`) { source in
            if Manifest.isUpstream(source.index.license) { return [] }
            let components = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true)
            guard components.contains("Tests"), !components.contains("Fixtures"),
                !components.contains(where: { $0.hasPrefix(".") })
            else { return [] }
            if let test = Manifest.Test(source), `Testing Outline`(of: source.tree).keepsForm(named: test.stem) { return [] }
            return TestingUntimedTestVisitor(in: source.tree).untimed()
        }
    }
#endif
