extension Rule.Source.Report {
    public enum Scope: Swift.String, Sendable, JSON.Coded {
        case workspace
        case partial
    }
}
