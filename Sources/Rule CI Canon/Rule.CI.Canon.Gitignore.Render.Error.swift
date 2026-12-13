import ASCII
public import Rule

extension Rule.CI.Canon.Gitignore.Render {
    public enum Error: Swift.Error, Sendable, Equatable {
        case terminatorAbsent
        case capabilityBlockAbsent
    }
}
