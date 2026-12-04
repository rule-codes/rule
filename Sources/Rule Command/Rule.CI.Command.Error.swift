public import Rule_CI_Model
public import Rule_Model

extension Rule.CI.Command {
    /// Every way the CI command family refuses, preserving the refusing
    /// domain's own typed error.
    public enum Error: Swift.Error {
        case command(Rule.CI.Command.Gitignore.Error)
        case unreadable(String)
    }
}

extension Rule.CI.Command.Error {
    public var message: String {
        switch self {
        case .command(let error): error.message

        case .unreadable(let path): "could not read `\(path)`"
        }
    }
}
