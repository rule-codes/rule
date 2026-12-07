extension Rule.Source.Execution {
    public enum Error: Swift.Error, Sendable, Equatable {
        case duplicate(Rule_Model::Rule.Source.Engine.ID)
    }
}
