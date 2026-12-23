#if Command
    internal import Rule
    import Rule_CI_Canon

    extension Rule.CI.Command.Gitignore {
        package enum Error: Swift.Error, Sendable, Equatable {
            case missingCommand
            case unknownCommand(String)
            case missingValue(String)
            case unknownArgument(String)
            case duplicateArgument(String)
            case missingRequiredArgument(String)
            case invalidCanon(String)
        }
    }

    extension Rule.CI.Command.Gitignore.Error {
        package var message: String {
            switch self {
            case .missingCommand:
                "expected render-gitignore"

            case .unknownCommand(let command):
                "unknown command `\(command)`"

            case .missingValue(let option):
                "\(option) requires a value"

            case .unknownArgument(let argument):
                "unknown argument `\(argument)`"

            case .duplicateArgument(let option):
                "\(option) may appear once"

            case .missingRequiredArgument(let option):
                "missing required \(option)"

            case .invalidCanon(let message):
                message
            }
        }
    }
#endif
