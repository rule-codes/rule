extension Rule.Source.Repair {
    public enum Capability: Hashable, Sendable {
        case automatic
        case guarded
        case transactional
        case unavailable(Rule_Model::Rule.Source.Reason)
    }
}
