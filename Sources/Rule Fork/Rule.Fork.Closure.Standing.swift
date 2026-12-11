public import Rule

extension Rule.Fork.Closure {
    public enum Standing: Swift.Sendable, Swift.Hashable {
        case forked(Swift.String)
        case wanted
        case unread
        case replaced(Swift.String)
    }
}
