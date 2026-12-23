#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Composition

    extension Rule.Application.Fork {
        package struct Grew: Sendable, Command::Command.`Protocol` {
            package var placement: Swift.String
            package var marks: Swift.String
            package var fork: Swift.String
            package var into: Swift.String
            package var output: Swift.String

            package init(
                placement: Swift.String = "work/placement.json",
                marks: Swift.String = "",
                fork: Swift.String = "",
                into: Swift.String = "work/grew.txt",
                output: Swift.String = ""
            ) {
                self.placement = placement
                self.marks = marks
                self.fork = fork
                self.into = into
                self.output = output
            }
        }
    }

    extension Rule.Application.Fork.Grew {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "grew",
                abstract: "Name the forks whose upstream has a tag newer than the version the fork matches.",
                discussion: """
                    --placement is rule.codes' placement.json. A fork that is not archived and states its upstream, the \
                    version it matches and its upstream's newest tag (latest) grew when latest is newer than the version \
                    it matches. A fork whose mark in --marks (a file named for the fork that holds a tag) holds latest \
                    was compared with that tag already, and is left out. --fork names one fork (owner/name) that is \
                    named whatever it matches or its mark holds. Each fork that is named is one line \
                    "owner/name matches latest" in --into. With --output, the line count=<number> is added to that \
                    file, as GitHub's step outputs take it. The exit status is 0 when the forks are named, 2 when the \
                    placement could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.placement, name: .long(.literal("placement")), placeholder: "file", help: .init(abstract: "rule.codes' placement.json (default: work/placement.json)."))
                Command::Command.Option(\.marks, name: .long(.literal("marks")), placeholder: "directory", help: .init(abstract: "The marks of the forks compared, one file each."))
                Command::Command.Option(\.fork, name: .long(.literal("fork")), placeholder: "owner/name", help: .init(abstract: "One fork to name whatever it matches."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "file", help: .init(abstract: "The file of the forks named (default: work/grew.txt)."))
                Command::Command.Option(\.output, name: .long(.literal("output")), placeholder: "file", help: .init(abstract: "A file of step outputs to add count to."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let rows = Self.rows(try Rule.Application.Sweep.read(placement))
                var named: [Row] = []
                for row in rows {
                    if !fork.isEmpty {
                        guard row.repository.lowercased() == fork.lowercased() else { continue }
                        print("\(row.repository) matches \(row.matches); its upstream's newest tag is \(row.latest); compared as asked")
                        named.append(row)
                    } else if !Self.newer(row.latest, than: row.matches) {
                        print("\(row.repository) matches \(row.matches), its upstream's newest tag")
                    } else if mark(of: row) == row.latest {
                        print("\(row.repository) matches \(row.matches); it was compared with \(row.latest) already")
                    } else {
                        print("\(row.repository) matches \(row.matches); its upstream's newest tag is \(row.latest)")
                        named.append(row)
                    }
                }
                try Rule.Application.Compose.make(Rule.Application.Sweep.Heads.directory(of: into))
                try Rule.Application.Compose.write(Self.text(named), at: into)
                guard !output.isEmpty else { return }
                let path = try Rule.Application.Compose.path(output)
                let earlier = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
                try Rule.Application.Compose.write(earlier + "count=\(named.count)\n", at: output)
            } catch {
                Console.Output.error("rule codes fork grew: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func mark(of row: Row) -> Swift.String? {
            guard !marks.isEmpty else { return nil }
            let name = row.repository.split(separator: "/").last.map(Swift.String.init) ?? row.repository
            guard let text = Rule.CI.Command.text(atPath: "\(marks)/\(name)") else { return nil }
            return Swift.String(text.filter { !$0.isWhitespace })
        }

        static func text(_ rows: [Row]) -> Swift.String {
            rows.map { "\($0.repository) \($0.matches) \($0.latest)\n" }.joined()
        }

        static func rows(_ placement: JSON) -> [Row] {
            (placement["placement"].array ?? []).compactMap { row in
                guard Swift.String(row["class"]) == "fork", row["archived"] != .bool(true) else { return nil }
                let repository = Swift.String(row["repository"])
                let upstream = Swift.String(row["upstream"])
                let matches = Swift.String(row["matches"])
                let latest = Swift.String(row["latest"])
                guard !repository.isEmpty, !upstream.isEmpty, !matches.isEmpty, !latest.isEmpty else { return nil }
                return Row(repository: repository, matches: matches, latest: latest)
            }
        }

        static func newer(_ one: Swift.String, than other: Swift.String) -> Swift.Bool {
            let left = chunks(one)
            let right = chunks(other)
            for (a, b) in zip(left, right) where a != b {
                if let x = Swift.Int(a), let y = Swift.Int(b) { return x > y }
                return a > b
            }
            return left.count > right.count
        }

        static func chunks(_ text: Swift.String) -> [Swift.String] {
            var chunks: [Swift.String] = []
            var current = ""
            var digits = false
            for character in text {
                let digit = character.isASCII && character.isNumber
                if !current.isEmpty, digit != digits {
                    chunks.append(current)
                    current = ""
                }
                digits = digit
                current.append(character)
            }
            if !current.isEmpty { chunks.append(current) }
            return chunks
        }
    }
#endif
