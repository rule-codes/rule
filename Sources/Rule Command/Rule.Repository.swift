#if Command
    import File_System
    import Git
    import Git_Client
    import Rule
    import Rule_Fork
    import Rule_Source_Workspace

    extension Rule.Repository {
        static func origin(_ remote: Swift.String) throws(Rule.Error) -> Rule.Repository.Slug {
            guard let repository = Rule.Source.Workspace.repository(remote: remote) else {
                throw .repository("cannot tell the repository from origin's URL \(remote); expected …/owner/name")
            }
            return repository
        }

        static func forked(at root: Swift.String) -> Swift.Bool {
            do {
                let remote = try Git.Client().remote("origin", at: try File.Path(root))
                return try Self.origin(remote).owner.description == Rule.forks
            } catch {
                return false
            }
        }

        static func isFork(_ row: Rule.Inventory.Row?, of origin: Rule.Repository.Slug) -> Swift.Bool {
            guard let upstream = row?.upstream.flatMap(Rule.Fork.Closure.Upstream.init) else { return false }
            return upstream.repository.description.lowercased() == origin.description.lowercased()
        }

        static func present(
            _ origin: Rule.Repository.Slug,
            in inventory: Rule.Inventory
        ) throws(Rule.Error) -> (repository: Rule.Repository.Slug, line: Swift.String?) {
            if let row = inventory["\(origin)"] { return (row.repository, nil) }
            let holders = inventory.holders(of: origin.name).filter { !Self.isFork(inventory["\($0)"], of: origin) }
            guard let holder = holders.first else { return (origin, nil) }
            guard holders.count == 1 else {
                throw .repository(
                    "origin names \(origin), which rule.codes' inventory does not hold, and the inventory holds "
                        + "\(origin.name) under \(holders.count) owners: \(holders.map(\.description).joined(separator: ", ")); "
                        + "set origin to the repository's present address"
                )
            }
            return (
                holder,
                "rule codes lint: origin names \(origin); rule.codes' inventory holds \(origin.name) under "
                    + "\(holder.owner), so it lints as \(holder)"
            )
        }
    }
#endif
