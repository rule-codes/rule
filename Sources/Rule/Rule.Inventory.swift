internal import JSON

extension Rule {
    /// census's inventory as rule.codes serves it at ``location``: one row for each public repository of every owner
    /// census places. A repository it holds no row for is private, or not placed: it is not public, and it has no
    /// class unless its caller gives one.
    public struct Inventory: Swift.Sendable, Swift.Equatable {
        /// The rows, by repository in lower case.
        private let rows: [Swift.String: Row]

        public init(rows: [Row]) {
            var keyed: [Swift.String: Row] = [:]
            for row in rows { keyed[row.repository.lowercased()] = row }
            self.rows = keyed
        }
    }
}

extension Rule.Inventory {
    /// Where rule.codes serves the document.
    public static let location: Swift.String = "https://rule.codes/repositories/placement.json"

    /// The document `{"placement": [row, …]}`, parsed from its bytes.
    ///
    /// - Throws: `.configuration` when the bytes are not JSON, hold no `placement` array, or hold a row without
    ///   `repository`.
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
            guard let repository = Swift.String(row["repository"] as JSON?), !repository.isEmpty else {
                throw .configuration("row \(index) of rule.codes' inventory names no repository")
            }
            rows.append(
                .init(
                    repository: repository,
                    owner: Swift.String(row["owner"] as JSON?) ?? "",
                    visibility: Swift.String(row["visibility"] as JSON?) ?? "",
                    archived: Swift.Bool(row["archived"]) ?? false,
                    kind: Swift.String(row["class"] as JSON?),
                    readme: Swift.String(row["readme"] as JSON?),
                    platforms: (row["platforms"].array ?? []).compactMap { Swift.String($0 as JSON?) },
                    embeddedTarget: Swift.String(row["embedded-target"] as JSON?),
                    upstream: Swift.String(row["upstream"] as JSON?),
                    matches: Swift.String(row["matches"] as JSON?),
                    ci: Swift.String(row["ci"] as JSON?),
                    depth: Swift.Int(row["depth"])
                )
            )
        }
        self.init(rows: rows)
    }

    /// The row of `repository`, `owner/name` matched without regard to case, or `nil` when the inventory holds none.
    public subscript(repository: Swift.String) -> Row? {
        rows[repository.lowercased()]
    }
}
