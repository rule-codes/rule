#if Command
    import File_System
    import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        struct Listing: Swift.Sendable {
            let list: Rule::Rule.Sweep.List
            let work: Swift.String
        }
    }

    extension Rule.Application.Sweep.Listing {
        static let file = "list.json"

        static let folder = "listed"

        init?(in work: Swift.String) throws(Rule::Rule.Error) {
            let path = try Rule.Application.Compose.path("\(work)/\(Self.file)")
            guard File(path).stat.isFile else { return nil }
            self.init(list: try .init(json: try Rule::Rule.Composition.text(at: path)), work: work)
        }

        static func tested(_ only: [Swift.String], in work: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            let only = Rule.Application.Sweep.Part.names(only)
            guard only.isEmpty else { return only }
            return try Self(in: work)?.list.rows ?? []
        }

        func strangers(among nodes: [Rule::Rule.Composition.Plan.Node]) -> [Swift.String] {
            let organizations = Swift.Set(Rule.organizations + list.repositories.map(\.owner))
            return nodes.flatMap { node in
                node.outside.filter { organizations.contains(Swift.String($0.prefix { $0 != "/" })) }.map { "\(node.name) takes \($0)" }
            }
        }

        func kept(_ kind: Swift.String) throws(Rule::Rule.Error) -> Rule::Rule.Sweep.List.Kept {
            try .init(lines: try Rule.Application.Sweep.lines("\(work)/\(Self.folder)-\(kind).jsonl"))
        }
    }
#endif
