internal import JSON

extension Rule {
    public struct Roles: Swift.Sendable, Swift.Equatable {
        private let holders: [Swift.String: Rule.Repository.Slug]

        public init(holders: [Swift.String: Rule.Repository.Slug] = [:]) {
            self.holders = holders
        }
    }
}

extension Rule.Roles {
    public static let location: Swift.String = "https://rule.codes/repositories/roles.json"

    public init(_ bytes: [Swift.UInt8]) throws(Rule.Error) {
        let document: JSON
        do throws(JSON.Error) {
            document = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
        } catch {
            throw .configuration("census's roles are not JSON: \(error)")
        }
        guard let roles = document["roles"].array else {
            throw .configuration("census's roles hold no roles array")
        }
        var holders: [Swift.String: Rule.Repository.Slug] = [:]
        for row in roles {
            guard let role = Swift.String(row["role"] as JSON?),
                let holder = Swift.String(row["holder"] as JSON?).flatMap({ Rule.Repository.Slug($0) })
            else { continue }
            holders[role] = holder
        }
        self.init(holders: holders)
    }

    public func holder(of role: Swift.String) -> Rule.Repository.Slug? {
        holders[role]
    }
}
