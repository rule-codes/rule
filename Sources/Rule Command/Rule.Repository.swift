#if Command
    import Rule
    import Rule_Source_Workspace

    extension Rule.Repository {
        static func origin(_ remote: Swift.String) throws(Rule.Error) -> Rule.Repository.Slug {
            guard let repository = Rule.Source.Workspace.repository(remote: remote) else {
                throw .repository("cannot tell the repository from origin's URL \(remote); expected …/owner/name")
            }
            return repository
        }

        static func present(
            _ origin: Rule.Repository.Slug,
            in inventory: Rule.Inventory
        ) throws(Rule.Error) -> (repository: Rule.Repository.Slug, line: Swift.String?) {
            if let row = inventory["\(origin)"] { return (row.repository, nil) }
            let holders = inventory.holders(of: origin.name)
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
