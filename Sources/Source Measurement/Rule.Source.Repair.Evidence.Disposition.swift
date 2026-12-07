extension Rule.Source.Repair.Evidence {
    public enum Disposition: Hashable, Sendable {
        case unchanged
        case edits([Edit])
        case refused(Rule_Model::Rule.Source.Reason)
    }
}
