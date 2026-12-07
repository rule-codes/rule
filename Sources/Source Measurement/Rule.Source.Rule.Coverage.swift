extension Rule.Source.Rule {
    public enum Coverage: Hashable, Sendable {
        case measured
        case unmeasured(Rule_Model::Rule.Source.Reason)
    }
}
