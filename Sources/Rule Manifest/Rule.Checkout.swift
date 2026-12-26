#if Manifest
    public import File_System
    public import Git
    public import Rule
    public import Rule_Checkout

    extension Rule.Checkout {
        public init(
            reading top: File.Path,
            repository: Rule.Repository.Slug,
            folder: Git.Path? = nil,
            targets: some Swift.Sequence<Swift.String> = [],
            kinds: some Swift.Sequence<Rule.Source.Kind> = []
        ) {
            let written = Swift.Set(targets).sorted()
            var packages = Manifest.Packages(top: top, folder: folder)
            let graph = packages.graph(at: packages.written)
            let leaf = packages.leaf(of: graph, folder: folder)
            self.init(
                repository: repository,
                folder: folder,
                dependencies: graph?.dependencies.map(\.identity) ?? [],
                targets: written,
                kinds: kinds,
                leaf: leaf?.leaf,
                inferred: leaf?.inferred ?? false,
                store: graph.map { packages.store(in: $0) } ?? false,
                facts: graph.map { graph in written.compactMap { packages.facts(of: $0, in: graph) } } ?? []
            )
        }
    }
#endif
