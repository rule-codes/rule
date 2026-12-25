#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Readme
    import Time

    extension Rule.Application {
        package struct Answers: Sendable, Command::Command.`Protocol` {
            package var host: Swift.String
            package var repository: Swift.String
            package var unlinted: Swift.Bool

            package init(host: Swift.String = "https://rule.codes", repository: Swift.String = "rule-codes/always", unlinted: Swift.Bool = false) {
                self.host = host
                self.repository = repository
                self.unlinted = unlinted
            }
        }
    }

    extension Rule.Application.Answers {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "answers",
                abstract: "Say whether each answer of rule.codes and the lint are there, and how old each is.",
                discussion: """
                    It asks the host for each answer that the commands of rule read (the guidance, the placement \
                    list, the roles, the checks, the readiness, the traits and one interface) and reads each as \
                    those commands do, so an answer in another form is as absent as one that does not come. It also \
                    lints the package of the current directory, to see that the lint measures; its findings do not \
                    count here. It prints one line for each, with the age where the answer gives its time. The exit \
                    status is 0 when all answer and 1 when one does not.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.host, name: .long(.literal("host")), placeholder: "address", help: .init(abstract: "The host to ask (default: https://rule.codes)."))
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The known package to ask about (default: rule-codes/always).")
                )
                Command::Command.Flag(\.unlinted, name: .long(.literal("without-lint")), help: .init(abstract: "Ask the host only."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            var rows: [Row] = []
            if !unlinted { rows.append(try await linted()) }
            for question in Question.allCases {
                let address = host + question.path(of: repository)
                let answer = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    try Rule::Rule.Inventory.attempt(address, writing: Self.trailer)
                }
                rows.append(Self.row(question, answer: answer.text, said: answer.said, repository: repository))
            }
            let now = Swift.Int(Time.Instant.realtime().seconds)
            for row in rows { print(row.line(at: now)) }
            let absent = rows.filter { $0.fault != nil }
            if !absent.isEmpty {
                Console.Output.error("rule codes answers: \(absent.count) of \(rows.count) do not answer: \(absent.map(\.name).joined(separator: ", "))\n")
                Process.Exit.normal(1)
            }
        }
    }

    extension Rule.Application.Answers {
        static let trailer: Swift.String = "\n%header{census-as-of}"

        static func row(_ question: Question, answer: Swift.String?, said: Swift.String, repository: Swift.String) -> Row {
            guard let answer else { return .init(name: question.rawValue, fault: said) }
            let end = answer.lastIndex(of: "\n") ?? answer.endIndex
            let text = Swift.String(answer[..<end])
            do throws(Rule::Rule.Error) {
                try question.read(text, repository: repository)
            } catch {
                return .init(name: question.rawValue, fault: "it cannot be read: \(error)")
            }
            let stated = question == .interface ? text : Swift.String(answer[end...].dropFirst())
            return .init(name: question.rawValue, at: Self.moment(stated))
        }

        static func moment(_ text: Swift.String) -> Swift.Int? {
            do throws(JSON.Error) {
                let document = try JSON.parse(text)
                return Swift.Int(document["run"]["at"]) ?? Swift.Int(document["at"])
            } catch {
                return nil
            }
        }

        func linted() async throws(Rule::Rule.Error) -> Row {
            let program = "\(try Rule::Rule.Source.Application.Executable.path())"
            let lint = try await Rule.Application.Sweep.Lint.run([program, "codes", "lint"])
            guard lint.code != 0, lint.code != 1 else { return .init(name: "lint") }
            let last = (lint.err + lint.out).split(whereSeparator: \.isNewline).last.map(Swift.String.init) ?? "it ended with \(lint.code)"
            return .init(name: "lint", fault: "it does not measure: \(last)")
        }
    }
#endif
