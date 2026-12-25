internal import Cardinal
internal import JSON

extension Rule {
    public struct Inventory: Swift.Sendable, Swift.Equatable {
        private let rows: [Swift.String: Row]

        public init(rows: [Row]) {
            var keyed: [Swift.String: Row] = [:]
            for row in rows { keyed[row.repository.description.lowercased()] = row }
            self.rows = keyed
        }
    }
}

extension Rule.Inventory {
    public static let location: Swift.String = "https://rule.codes/repositories/placement.json"
    public static let catalogue: Swift.String = "https://rule.codes/packages.json"

    public init(_ bytes: [Swift.UInt8]) throws(Rule.Error) {
        let document: JSON
        do throws(JSON.Error) {
            document = try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
        } catch {
            throw .configuration("rule.codes' inventory is not JSON: \(error)")
        }
        guard let placement = document["placement"].array else {
            throw .configuration("rule.codes' inventory holds no placement array")
        }
        var rows: [Row] = []
        rows.reserveCapacity(placement.count)
        for (index, row) in placement.enumerated() {
            guard let repository = Swift.String(row["repository"] as JSON?).flatMap({ Rule.Repository.Slug($0) }) else {
                throw .configuration("row \(index) of rule.codes' inventory names no repository as owner/name")
            }
            rows.append(
                .init(
                    repository: repository,
                    owner: Swift.String(row["owner"] as JSON?) ?? "",
                    visibility: Swift.String(row["visibility"] as JSON?) ?? "",
                    archived: Swift.Bool(row["archived"]) ?? false,
                    kind: Swift.String(row["class"] as JSON?),
                    description: Swift.String(row["description"] as JSON?),
                    readme: Swift.String(row["readme"] as JSON?),
                    platforms: (row["platforms"].array ?? []).compactMap { Swift.String($0 as JSON?) },
                    embeddedTarget: Swift.String(row["embedded-target"] as JSON?),
                    upstream: Swift.String(row["upstream"] as JSON?),
                    matches: Swift.String(row["matches"] as JSON?),
                    baseline: Swift.String(row["baseline"] as JSON?),
                    ci: Swift.String(row["ci"] as JSON?),
                    depth: Swift.Int(row["depth"]).flatMap(Swift.UInt.init(exactly:)).map(Cardinal.init),
                    vendor: Swift.String(row["vendor"] as JSON?),
                    clash: Swift.String(row["clash"] as JSON?),
                    later: try Self.later(row["later"].array ?? [], of: repository),
                    platform: Swift.Bool(row["platform"]) ?? false,
                    layer: Swift.String(row["layer"] as JSON?).flatMap(Rule.Repository.Layer.init(rawValue:))
                )
            )
        }
        self.init(rows: rows)
    }

    private static func later(_ stated: [JSON], of repository: Rule.Repository.Slug) throws(Rule.Error) -> [Row.Later] {
        var later: [Row.Later] = []
        for item in stated {
            guard let document = Swift.String(item["document"] as JSON?), let follows = Swift.Bool(item["follows"]),
                let reason = Swift.String(item["reason"] as JSON?)
            else { throw .configuration("\(repository) states a later document in rule.codes' inventory that is no document, follows and reason") }
            later.append(.init(document: document, follows: follows, reason: reason))
        }
        return later
    }

    public subscript(repository: Swift.String) -> Row? {
        rows[repository.lowercased()]
    }

    public func namespaces(of name: Swift.String) -> Swift.Set<Swift.String> {
        let words = name.lowercased().split(separator: "-")
        guard words.count > 1, Rule.Repository.Name.namespace(name) == nil else { return [] }
        var held: Swift.Set<Swift.String> = []
        for count in 1..<words.count {
            let prefix = words.prefix(count).joined(separator: "-")
            if !holders(of: prefix).isEmpty || !holders(of: "\(prefix)-publications").isEmpty { held.insert(prefix) }
        }
        return held
    }

    public func neighbours(of name: Swift.String) -> Swift.Set<Swift.String> {
        let own = name.lowercased()
        guard let authority = own.split(separator: "-").first else { return [] }
        return Swift.Set(
            rows.values.map { $0.repository.name.lowercased() }.filter { other in
                other.hasPrefix("\(authority)-") && other != own && !own.hasPrefix("\(other)-") && Rule.Repository.Name.namespace(other) == nil
            }
        )
    }

    public var forks: [Row] {
        rows.values.filter { $0.kind == "fork" && !$0.archived }.sorted { $0.repository.description < $1.repository.description }
    }

    public func holders(of name: Swift.String) -> [Rule.Repository.Slug] {
        let wanted = name.lowercased()
        return rows.values.map(\.repository)
            .filter { $0.name.lowercased() == wanted }
            .sorted { $0.description < $1.description }
    }
}
