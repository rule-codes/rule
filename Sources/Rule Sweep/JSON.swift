#if Command
    package import JSON

    extension JSON {
        package func owned(by owner: Swift.String) -> JSON {
            guard let members = object else { return self }
            return .object(members.filter { $0.key != "owner" }.map { ($0.key, $0.value) } + [("owner", .string(owner))])
        }
    }

    extension JSON {
        package func owned(by owners: [Swift.String: Swift.String]) -> JSON {
            guard let members = object else { return self }
            let named = owners.sorted { $0.key < $1.key }.map { ($0.key, JSON.string($0.value)) }
            return .object(members.filter { $0.key != "owners" && $0.key != "owner" }.map { ($0.key, $0.value) } + [("owners", .object(named))])
        }
    }
#endif
