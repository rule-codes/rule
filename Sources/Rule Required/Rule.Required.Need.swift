#if Command
    internal import Rule

    extension Rule.Required {
        enum Need: Hashable, Sendable {
            case use(Swift.Set<Swift.String>)
            case set(Swift.String)
            case all(Swift.Set<Swift.String>, listed: Swift.String?)
            case absent(Swift.String)
            case refusal(Swift.String, error: Swift.String)
            case law(type: Swift.String, conformance: Swift.String)
            case trip(type: Swift.String, conformance: Swift.String)
            case shown(Swift.Set<Swift.String>)
            case type(Swift.String)
        }
    }
#endif
