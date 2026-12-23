#if Command
    package import Rule

    extension Rule.CI.Command {
        package enum Error: Swift.Error {
            case command(Rule.CI.Command.Gitignore.Error)
            case unreadable(String)
        }
    }

    extension Rule.CI.Command.Error {
        package var message: String {
            switch self {
            case .command(let error): error.message

            case .unreadable(let path): "could not read `\(path)`"
            }
        }
    }
#endif
