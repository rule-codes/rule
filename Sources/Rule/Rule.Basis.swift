extension Rule {
    public enum Basis: Hashable, Sendable {
        case judgement(String?)
        case test(String)
        case link(String)
        case unstated
    }
}
