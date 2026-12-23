#if Command
    internal import Rule

    extension Rule.Repository.Policy.Repository {
        enum CodingKeys: String, CodingKey {
            case id
            case name
            case fullName = "full_name"
            case visibility
            case archived
            case disabled
            case fork
            case size
        }
    }
#endif
