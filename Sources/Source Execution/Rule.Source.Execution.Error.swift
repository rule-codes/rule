extension Rule.Source.Execution {
    public enum Error: Swift.Error, Sendable, Equatable {
        case duplicate(Rule::Rule.Source.Engine.ID)
    }
}
