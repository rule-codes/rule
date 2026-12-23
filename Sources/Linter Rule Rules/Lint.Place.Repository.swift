#if Command
    public import Lint_Place
    public import Rule

    extension Lint.Place.Repository {
        public init(_ repository: Rule.Repository.Coordinate, standing: Rule.Repository.Standing) {
            self.init(
                repository.name,
                kind: standing.kind,
                namespaces: standing.namespaces,
                neighbours: standing.neighbours
            )
        }
    }
#endif
