#if Command
    package import Command
    import Environment
    package import Rule

    extension Rule.Application.Sweep {
        package struct Credential: Sendable, Command::Command.`Protocol` {
            package var action: Swift.String

            package init(action: Swift.String = "") {
                self.action = action
            }
        }
    }

    extension Rule.Application.Sweep.Credential {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "credential",
                abstract: "A git credential helper that reads the private repositories of rule-codes and rule-works with their owner's read-only token.",
                discussion: """
                    git runs it with the action get, store or erase and gives it the request on standard input; it needs \
                    credential.useHttpPath to see the owner. For get on github.com, it answers a repository of \
                    rule-codes with MACOS_READ_RULE_CODES and one of rule-works with MACOS_READ_RULE_WORKS. Another \
                    request, another action or an empty variable answers nothing, so git goes on as without a helper. \
                    The token is never printed to the log: git reads it from this helper's output.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Positional<Self, Swift.String>(
                    \.action,
                    name: "action",
                    placeholder: "action",
                    help: .init(abstract: "What git asks: get, store or erase.")
                )
            }
        }

        package static let variables: [Swift.String: Swift.String] = [
            "rule-codes": "MACOS_READ_RULE_CODES",
            "rule-works": "MACOS_READ_RULE_WORKS",
        ]

        package static func variable(action: Swift.String, request: [Swift.String]) -> Swift.String? {
            guard action == "get" else { return nil }
            var host = ""
            var path = ""
            for line in request {
                if line.hasPrefix("host=") { host = Swift.String(line.dropFirst(5)) }
                if line.hasPrefix("path=") { path = Swift.String(line.dropFirst(5)) }
            }
            guard host == "github.com" else { return nil }
            return variables[Swift.String(path.prefix { $0 != "/" })]
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            var request: [Swift.String] = []
            while let line = Swift.readLine(), !line.isEmpty { request.append(line) }
            guard let variable = Self.variable(action: action, request: request),
                let token = Environment.read(variable), !token.isEmpty
            else { return }
            print("username=x-access-token\npassword=\(token)")
        }
    }
#endif
