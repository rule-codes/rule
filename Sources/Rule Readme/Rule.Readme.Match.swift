public import Rule

extension Rule.Readme {
    public enum Match: Sendable, Hashable {
        case strict
        case loose
    }
}
