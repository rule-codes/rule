#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Expiry: Sendable, Command::Command.`Protocol` {
            package var secret: Swift.String
            package var expires: Swift.String

            package init(secret: Swift.String = "", expires: Swift.String = "") {
                self.secret = secret
                self.expires = expires
            }
        }
    }

    extension Rule.Application.Sweep.Expiry {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "expiry",
                abstract: "Compare the day a secret's token expires with today, by GitHub's clock.",
                discussion: """
                    --expires is the day the token in the secret --secret expires, as YYYY-MM-DD. GitHub's clock gives \
                    today, through gh with GH_TOKEN. From 30 days before that day a warning names the secret to renew; \
                    from that day on the exit status is 1. The warning and the error also go to GITHUB_STEP_SUMMARY when \
                    that is set. The exit status is 2 when the day or GitHub's clock cannot be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.secret, name: .long(.literal("secret")), placeholder: "name", help: .init(abstract: "The name of the secret that holds the token."))
                Command::Command.Option(\.expires, name: .long(.literal("expires")), placeholder: "YYYY-MM-DD", help: .init(abstract: "The day the token expires."))
            }
        }

        package static func verdict(expires: Swift.Int, today: Swift.Int) -> Verdict {
            let left = expires - today
            if left <= 0 { return .expired }
            if left <= 30 { return .expiring(left: left) }
            return .valid(left: left)
        }

        package static func line(_ verdict: Verdict, secret: Swift.String, expires: Swift.String) -> Swift.String {
            switch verdict {
            case .valid(let left): "The secret \(secret) expires on \(expires), in \(left) days"
            case .expiring(let left): "The secret \(secret) expires on \(expires), in \(left) days: renew it"
            case .expired: "The secret \(secret) expired on \(expires): renew it"
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            guard !secret.isEmpty, let day = Rule.Application.Sweep.Claim.seconds("\(expires)T00:00:00Z") else {
                Console.Output.error("rule codes sweep expiry: --secret and --expires YYYY-MM-DD are needed\n")
                Process.Exit.normal(2)
            }
            let answer = await Rule.Application.Sweep.Claim.gh(["api", "-i", "rate_limit"])
            guard let now = Rule.Application.Sweep.Claim.date(headers: Rule.Application.Sweep.Claim.split(answer.out).headers) else {
                Console.Output.error("rule codes sweep expiry: GitHub's clock could not be read\n")
                Process.Exit.normal(2)
            }
            let verdict = Self.verdict(expires: day / 86_400, today: (now - (now % 86_400 + 86_400) % 86_400) / 86_400)
            let line = Self.line(verdict, secret: secret, expires: expires)
            switch verdict {
            case .valid:
                print(line)

            case .expiring:
                print("::warning::\(line)")
                try summarize(line)

            case .expired:
                print("::error::\(line)")
                try summarize(line)
                Process.Exit.normal(1)
            }
        }

        private func summarize(_ line: Swift.String) throws(Rule::Rule.Error) {
            guard let summary = Environment.read("GITHUB_STEP_SUMMARY"), !summary.isEmpty else { return }
            let path = try Rule.Application.Compose.path(summary)
            let before = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
            try Rule.Application.Compose.write(before + line + ".\n", at: summary)
        }
    }
#endif
