public import Rule
import Rule_CI_Canon

extension Rule.CI.Command {
    public enum Gitignore {
        public enum Action: Sendable, Equatable {
            case render(canon: String, target: String?)
        }

        public enum Error: Swift.Error, Sendable, Equatable {
            case missingCommand
            case unknownCommand(String)
            case missingValue(String)
            case unknownArgument(String)
            case duplicateArgument(String)
            case missingRequiredArgument(String)
            case invalidCanon(String)

            public var message: String {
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

        public static func parse(_ arguments: [String]) throws(Error) -> Action {
            guard let command = arguments.first else { throw .missingCommand }
            switch command {
            case "render-gitignore":
                let values = try values(arguments.dropFirst(), admitting: ["--canon", "--target"])
                guard let canon = values["--canon"] else {
                    throw .missingRequiredArgument("--canon")
                }
                return .render(canon: canon, target: values["--target"])

            default:
                throw .unknownCommand(command)
            }
        }

        public static func render(canon: String, target: String?) throws(Error) -> String {
            do throws(Rule.CI.Canon.Gitignore.Render.Error) {
                return try Rule.CI.Canon.Gitignore.Render(
                    canon: .init(canon)
                )(over: target.map(Rule.CI.Canon.Gitignore.init))
            } catch {
                throw .invalidCanon(error.message)
            }
        }

        private static func values(
            _ arguments: ArraySlice<String>,
            admitting options: Set<String>
        ) throws(Error) -> [String: String] {
            var values: [String: String] = [:]
            var iterator = arguments.makeIterator()
            while let option = iterator.next() {
                guard options.contains(option) else { throw .unknownArgument(option) }
                guard let value = iterator.next(), !value.hasPrefix("--") else {
                    throw .missingValue(option)
                }
                guard values[option] == nil else { throw .duplicateArgument(option) }
                values[option] = value
            }
            return values
        }
    }
}
