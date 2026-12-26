#if Command
    import Console
    import File_System
    import JSON
    import Rule
    import Rule_Compare
    import Rule_Composition
    import Rule_Counted
    import Rule_Sweep
    import Version

    extension Rule.Application.Tag {
        static func absent(among members: [Rule::Rule.Composition.Member], pinned: [Pin], counting: Swift.Bool) -> [Swift.String] {
            let absent = Rule::Rule.Composition.absences(among: members, organization: Rule.organization).map(\.name)
            guard counting else { return absent }
            let held = Swift.Set(pinned.map(\.name) + absent)
            return absent + Rule::Rule.Counted.Scratch.measuring.filter { !held.contains($0) }
        }

        static func list(
            _ snapshot: [Pin],
            of members: [Rule::Rule.Composition.Member],
            in root: Swift.String
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Sweep.List {
            var entries: [Rule::Rule.Sweep.List.Entry] = []
            for pin in snapshot { entries.append(try pin.entry) }
            let folder = "\(root)/resolution"
            Rule.Application.Sweep.remove(folder)
            try Rule.Application.Compose.make(folder)
            let directory = File.Directory(try Rule.Application.Compose.path(folder))
            let composition = try Rule::Rule.Composition(members, traits: .declared, deprecations: .stated)
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try composition.write(into: directory) }
            let resolved = try await Rule.Application.Sweep.Lint.run(["swift", "package", "resolve", "--package-path", folder])
            guard resolved.code == 0 else { throw .process("the snapshot does not resolve: \(resolved.err)") }
            let file = try Rule.Application.Compose.path("\(folder)/Package.resolved")
            if File(file).stat.isFile { entries += try packages(in: try Rule::Rule.Composition.text(at: file)) }
            let list = try Rule::Rule.Sweep.List(entries)
            try Rule.Application.Compose.write(list.text, at: "\(root)/snapshot.json")
            print("the snapshot's digest is \(list.digest), with \(list.versions.count) packages from outside")
            return list
        }

        static func packages(in resolved: Swift.String) throws(Rule::Rule.Error) -> [Rule::Rule.Sweep.List.Entry] {
            let pins = try Rule::Rule.Compare.Pins(json: resolved)
            return try pins.pins.sorted { "\($0.key)" < "\($1.key)" }.map { slug, pin throws(Rule::Rule.Error) in
                guard let version = pin.version.flatMap(Version.Semantic.init(parsing:)) else { throw .configuration("\(slug) resolved to no version, so no list can hold it") }
                return .init(name: "\(slug)", sha: pin.revision, role: .package, version: version)
            }
        }
    }
#endif
