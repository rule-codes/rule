#if Command
    public import Rule

    extension Rule.Repository.Policy {
        public enum Reporting: String, Codable, Equatable, Sendable {
            case disabled
            case enabled
        }
    }
#endif
