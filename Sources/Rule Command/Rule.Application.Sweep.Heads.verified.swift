#if Command
    import Console
    import Environment
    import Git
    import Rule
    import Rule_Sweep

    extension Rule.Application.Sweep.Heads {
        func listed() async throws(Rule::Rule.Error) -> [Entry] {
            guard at.isEmpty else { throw .configuration("--list and --at do not go together: a list with another commit is another list") }
            let named = Environment.read("GITHUB_REPOSITORY") ?? ""
            let repository = named.isEmpty ? "\(Rule.organization)/.github" : named
            let kept = try await Self.raw(try Rule::Rule.Sweep.List.file(list), of: repository)
            let list = try Self.verified(kept, as: list)
            let folder = Self.directory(of: into)
            try Rule.Application.Compose.make(folder)
            try Rule.Application.Compose.write(list.text, at: "\(folder)/\(Rule.Application.Sweep.Listing.file)")
            let held = Swift.Set(list.repositories.map(\.repository))
            let unknown = Rule.Application.Sweep.Part.names([only ?? ""]).filter { !held.contains($0) }
            guard unknown.isEmpty else { throw .configuration("--only names \(unknown.joined(separator: ", ")), which the list does not hold") }
            for file in await Self.results(of: repository) {
                let text = try await Self.raw("\(Rule.Application.Sweep.Listing.folder)/\(file)", of: repository)
                try Rule.Application.Compose.write(text, at: "\(folder)/\(Rule.Application.Sweep.Listing.folder)-\(file)")
            }
            print("the list \(self.list): \(list.repositories.count) repositories, \(list.rows.count) of them rows, \(list.versions.count) packages from outside")
            return Self.entries(of: list)
        }

        static func verified(_ text: Swift.String, as digest: Swift.String) throws(Rule::Rule.Error) -> Rule::Rule.Sweep.List {
            let list = try Rule::Rule.Sweep.List(json: text)
            guard list.digest == digest else { throw .configuration("the list kept as \(digest) has the digest \(list.digest)") }
            return list
        }

        static func entries(of list: Rule::Rule.Sweep.List) -> [Entry] {
            list.repositories.map { .init(name: $0.repository, owner: $0.owner, sha: $0.sha.description) }
        }

        func tools() async throws(Rule::Rule.Error) -> [Entry] {
            var tools: [Entry] = []
            for pin in pins where !pin.contains("=") || pin.hasSuffix("=") {
                let name = Swift.String(pin.prefix { $0 != "=" })
                let sha = try await Self.gh(["api", "repos/\(Rule.organization)/\(name)/commits/main", "--jq", ".sha"])
                tools.append(.init(name: name, owner: Rule.organization, sha: Swift.String(sha.filter { !$0.isWhitespace })))
            }
            return tools
        }

        private static func raw(_ file: Swift.String, of repository: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            try await gh(["api", "-H", "Accept: application/vnd.github.raw", "repos/\(repository)/contents/\(file)?ref=sweeps"])
        }

        private static func results(of repository: Swift.String) async -> [Swift.String] {
            do throws(Rule::Rule.Error) {
                let names = try await gh(["api", "repos/\(repository)/contents/\(Rule.Application.Sweep.Listing.folder)?ref=sweeps", "--jq", ".[].name"])
                return names.split(separator: "\n").map(Swift.String.init).filter { $0.hasSuffix(".jsonl") }
            } catch {
                Console.Output.error("no result is kept for lists: \(error)\n")
                return []
            }
        }
    }
#endif
