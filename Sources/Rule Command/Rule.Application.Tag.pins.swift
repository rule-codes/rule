#if Command
    import Git
    import JSON
    import Rule
    import Rule_Composition

    extension Rule.Application.Tag {
        func swept() async throws(Rule::Rule.Error) -> Swift.Int32 {
            let reference = try Self.reference(version)
            let release = try Release(version)
            let names = try Self.names(repositories)
            guard names.count == 1 else {
                throw .configuration("--sweep takes one repository: the snapshot is that package and every package it depends on")
            }
            guard !closed else { throw .configuration("--sweep builds nothing, so it does not go with --closed") }
            let built = try Swept(
                try await Rule.Inventory.text(checks, from: Swept.location, as: "census's checks", option: "--checks")
            )
            let root = try Self.root(into)
            let fleet = "\(root)/fleet"
            Rule.Application.Sweep.remove(fleet)
            try Rule.Application.Compose.make(fleet)

            var snapshot = try await Self.pins(of: names, tag: reference, built: built)
            var members = try await Self.members(snapshot, in: fleet)
            while true {
                let absent = Rule::Rule.Composition.absences(among: members, organization: Rule.organization).map(\.name)
                guard !absent.isEmpty else { break }
                let pins = try await Self.pins(of: absent, tag: reference, built: built)
                snapshot += pins
                members += try await Self.members(pins, in: fleet)
            }
            try Rule.Application.Compose.write(
                JSON.array(snapshot.map(\.json)).serialize() + "\n",
                at: "\(root)/snapshot.json"
            )
            print("snapshot of \(names[0]): \(snapshot.count) commits, in \(root)/snapshot.json")

            let takes = Swift.Dictionary(
                members.map { ("\($0.name)", $0.remotes(in: Rule.organization)) },
                uniquingKeysWith: { first, _ in first }
            )
            let rowNames = Swift.Set(snapshot.filter { $0.role == .row }.map(\.name))
            let rows = members.filter { rowNames.contains("\($0.name)") }
            let manifests = try await release.check(rows, in: fleet, into: "\(root)/manifests")
            var reasons: [Swift.String: [Swift.String]] = [:]
            for pin in snapshot where pin.role == .row {
                reasons[pin.name] = built.reasons(pin.name, at: pin.sha) + (manifests[pin.name] ?? [])
            }
            let table = Table(version: version, snapshot: snapshot, takes: takes, reasons: reasons)
            for line in table.lines { print(line) }
            print("dry run: no tag was made")
            return table.wanted.allSatisfy(\.may) ? 0 : 1
        }

        static func pins(
            of names: [Swift.String],
            tag: Git.Ref.Name,
            built: Swept
        ) async throws(Rule::Rule.Error) -> [Pin] {
            zip(names, try await heads(of: names, tag: tag)).map { name, head in
                head.released
                    ? Pin(name: name, sha: head.sha, role: .released)
                    : Pin(name: name, sha: built.head(of: name) ?? head.sha, role: .row)
            }
        }
    }
#endif
