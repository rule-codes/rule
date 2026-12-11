extension Rule.Source.Report.Commitment.Engine {
    public enum Controls: Swift.String, Sendable, JSON.Coded {
        case required
        case transitionalExternal = "transitional-external"
    }
}
