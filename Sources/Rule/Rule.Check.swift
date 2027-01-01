extension Rule {
    public enum Check: Hashable, Sendable {
        case detector(sees: String, repair: Repair)
        case none(why: String)
        case wanted(issue: String)
    }
}

extension Rule.Check {
    public var sees: String? {
        if case .detector(let sees, _) = self { sees } else { nil }
    }
}
