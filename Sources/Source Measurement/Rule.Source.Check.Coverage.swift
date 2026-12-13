extension Rule.Source.Check {
    package enum Coverage: Hashable, Sendable {
        case measured
        case unmeasured(Rule::Rule.Source.Reason)
    }
}
