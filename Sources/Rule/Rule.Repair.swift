extension Rule {
    public enum Repair: Hashable, Sendable {
        case cheap
        case expensive(why: String)
    }
}
