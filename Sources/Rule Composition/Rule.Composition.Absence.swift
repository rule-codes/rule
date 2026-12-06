public import Rule_Model
public import Package_Manager

extension Rule.Composition {
    /// A repository of the organization that a member takes from its address and that is not a member.
    ///
    /// Such a repository is fetched, and its own manifest names members by address while the composition has
    /// them at a path. SwiftPM 6.4 then never ends loading the graph, so a composition holds every repository of
    /// the organization that a member depends on.
    public struct Absence: Swift.Sendable, Swift.Equatable {
        /// The repository's name.
        public var name: Swift.String
        /// The members that name it, in the order of their names.
        public var users: [Package.Name]

        public init(name: Swift.String, users: [Package.Name]) {
            self.name = name
            self.users = users
        }
    }
}

extension Rule.Composition.Member {
    /// The repositories of the organization this member takes from their address: their names in lower case.
    public func remotes(in organization: Swift.String) -> Swift.Set<Swift.String> {
        var names: Swift.Set<Swift.String> = []
        for dependency in manifest.dependencies {
            guard case .sourceControl(_, .remote(let address), _) = dependency.source else { continue }
            names.formUnion(Rule.Composition.repositories(of: organization, namedIn: "\"\(address)\""))
        }
        return names
    }
}

extension Rule.Composition {
    /// The repositories of the organization that a member takes from their address and that are not members, in
    /// the order of their names.
    public static func absences(among members: [Member], organization: Swift.String) -> [Absence] {
        var remotes: [Package.Name: Swift.Set<Swift.String>] = [:]
        for member in members { remotes[member.name] = member.remotes(in: organization) }
        return absences(of: remotes)
    }

    /// The names that a member takes from their address and that no member has, given each member's names.
    public static func absences(of remotes: [Package.Name: Swift.Set<Swift.String>]) -> [Absence] {
        let present = Swift.Set(remotes.keys.map { "\($0)" })
        var users: [Swift.String: [Package.Name]] = [:]
        for (member, names) in remotes {
            for name in names where !present.contains(name) {
                users[name, default: []].append(member)
            }
        }
        return users.keys.sorted().map { name in
            .init(name: name, users: (users[name] ?? []).sorted { "\($0)" < "\($1)" })
        }
    }

    /// The repositories of the organization that a text names by address, `…/<organization>/<name>` with or
    /// without `.git`, before the quote that ends the address: their names in lower case. The text is a manifest,
    /// or one address in quotes.
    public static func repositories(of organization: Swift.String, namedIn text: Swift.String) -> Swift.Set<Swift.String> {
        let marker = Swift.Array("/\(organization.lowercased())/".utf8)
        let bytes = Swift.Array(text.lowercased().utf8)
        var names: Swift.Set<Swift.String> = []
        guard bytes.count >= marker.count else { return names }
        var index = 0
        while index + marker.count <= bytes.count {
            guard Swift.Array(bytes[index..<(index + marker.count)]) == marker else {
                index += 1
                continue
            }
            var end = index + marker.count
            while end < bytes.count, bytes[end] != UInt8(ascii: "\""), bytes[end] != UInt8(ascii: "/"), bytes[end] > 0x20 {
                end += 1
            }
            var name = Swift.String(decoding: bytes[(index + marker.count)..<end], as: Swift.UTF8.self)
            if name.hasSuffix(".git") { name.removeLast(4) }
            if !name.isEmpty, end < bytes.count, bytes[end] == UInt8(ascii: "\"") { names.insert(name) }
            index = end
        }
        return names
    }
}
