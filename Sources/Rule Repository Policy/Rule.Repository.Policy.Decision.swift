#if Command
    public import Rule

    extension Rule.Repository.Policy {
        public enum Decision: Equatable, Sendable {
            case excluded(Exclusion)
            case converged
            case enable
        }
    }
#endif
