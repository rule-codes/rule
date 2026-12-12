public import Rule

extension Rule.CI.Command {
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
