extension Rule.Source.Measurement {
    public enum Verdict: Sendable {
        case clean
        case findings([Rule_Model::Rule.Source.Finding])
        case unmeasured([Rule_Model::Rule.Source.Reason])
        case notRequested
    }
}
