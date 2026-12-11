extension Rule.Source.Artifact {
    public enum Verdict: Sendable {
        case clean
        case findings([Rule::Rule.Source.Reason])
        case unmeasured([Rule::Rule.Source.Reason])
    }
}

extension Rule.Source.Artifact.Verdict: JSON.Coded {

    public static var coder: Coder { Coder() }
}
