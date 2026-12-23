#if Command
    import Rule

    extension Rule.Roles {
        static let help: Swift.String =
            "A local copy of census's roles (default: fetched from \(Rule.Roles.location))."

        static func obtain(_ path: Swift.String) async throws(Rule.Error) -> Self {
            try Self(Swift.Array(try await text(path).utf8))
        }

        static func text(_ path: Swift.String) async throws(Rule.Error) -> Swift.String {
            try await Rule.Inventory.text(path, from: location, as: "census's roles", option: "--roles")
        }
    }
#endif
