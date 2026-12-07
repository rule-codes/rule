extension Rule.Source.Check {
    public enum Coverage: Hashable, Sendable {
        case measured
        case unmeasured(Rule::Rule.Source.Reason)
    }
}
