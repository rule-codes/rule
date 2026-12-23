#if Command
    internal import Package_Manager
    package import Package_Manager_Model
    internal import Product_Macro
    package import Rule

    extension Rule.Composition {
        @Memberwise
        package struct Absence: Swift.Sendable, Swift.Equatable {
            package var name: Swift.String
            package var users: [Package.Name]
        }
    }

    extension Rule.Composition.Member {
        package func remotes(in organization: Swift.String) -> Swift.Set<Swift.String> {
            remotes(in: [organization])
        }

        package func remotes(in organizations: [Swift.String]) -> Swift.Set<Swift.String> {
            var names: Swift.Set<Swift.String> = []
            for address in addresses {
                names.formUnion(Rule.Composition.repositories(of: organizations, namedIn: "\"\(address)\""))
            }
            return names
        }

        package func address(of name: Swift.String, in organizations: [Swift.String]) -> Swift.String? {
            addresses.first { Rule.Composition.repositories(of: organizations, namedIn: "\"\($0)\"").contains(name) }
        }

        private var addresses: [Swift.String] {
            manifest.dependencies.compactMap { dependency -> Swift.String? in
                guard case .sourceControl(_, .remote(let address), _) = dependency.source else { return nil }
                return "\(address)"
            }
        }
    }

    extension Rule.Composition {
        package static func absences(among members: [Rule.Composition.Member], organization: Swift.String) -> [Absence] {
            absences(among: members, organizations: [organization])
        }

        package static func absences(among members: [Rule.Composition.Member], organizations: [Swift.String]) -> [Absence] {
            var remotes: [Package.Name: Swift.Set<Swift.String>] = [:]
            for member in members { remotes[member.name] = member.remotes(in: organizations) }
            return absences(of: remotes)
        }

        package static func absences(of remotes: [Package.Name: Swift.Set<Swift.String>]) -> [Absence] {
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

        package static func repositories(of organizations: [Swift.String], namedIn text: Swift.String) -> Swift.Set<Swift.String> {
            organizations.reduce(into: []) { names, organization in
                names.formUnion(repositories(of: organization, namedIn: text))
            }
        }

        package static func repositories(namedIn text: Swift.String) -> Swift.Set<Swift.String> {
            Swift.Set(
                text.lowercased().split(separator: "\"").compactMap { address in
                    guard let host = address.firstRange(of: "github.com/") ?? address.firstRange(of: "github.com:") else { return nil }
                    let path = address[host.upperBound...]
                    let parts = (path.hasSuffix(".git") ? path.dropLast(4) : path).split(separator: "/", omittingEmptySubsequences: false)
                    guard parts.count == 2, parts.allSatisfy({ !$0.isEmpty && !$0.contains(where: \.isWhitespace) }) else { return nil }
                    return parts.joined(separator: "/")
                }
            )
        }

        package static func repositories(of organization: Swift.String, namedIn text: Swift.String) -> Swift.Set<Swift.String> {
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
#endif
