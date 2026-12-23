#if Command
    public import Rule

    extension Rule.Repository.Policy.Manifest {
        public enum Error: Swift.Error, Sendable, Equatable {
            case unreadableRoot(String)
        }
    }
#endif
