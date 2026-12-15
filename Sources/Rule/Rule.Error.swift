extension Rule {
    public enum Error: Swift.Error, CustomStringConvertible {
        case configuration(Swift.String)
        case filesystem(Swift.String)
        case process(Swift.String)
        case repository(Swift.String)
        case unmeasured(Swift.String)
    }
}

extension Rule.Error {
    public var description: Swift.String {
        switch self {
        case .configuration(let message): message
        case .filesystem(let message): message
        case .process(let message): message
        case .repository(let message): message
        case .unmeasured(let message): "UNMEASURED: \(message)"
        }
    }
}
