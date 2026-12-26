#if Command
    package import Git
    package import JSON
    package import Rule
    package import Version

    extension Rule.Sweep.List {
        package struct Entry: Swift.Sendable, Swift.Equatable {
            package let name: Swift.String
            package let sha: Git.Object.ID
            package let role: Role
            package let version: Version.Semantic?

            package init(name: Swift.String, sha: Git.Object.ID, role: Role = .row, version: Version.Semantic? = nil) {
                self.name = name
                self.sha = sha
                self.role = role
                self.version = version
            }
        }
    }

    extension Rule.Sweep.List.Entry {
        package init(json: JSON) throws(Rule.Error) {
            let name = Swift.String(json["name"])
            let parts = name.split(separator: "/", omittingEmptySubsequences: false)
            guard let sha = Git.Object.ID(rawValue: Swift.String(json["sha"])),
                let role = Rule.Sweep.List.Role(rawValue: Swift.String(json["role"])),
                (1...2).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
            else { throw .configuration("the list holds a row with no repository, commit or role: \(json.serialize())") }
            let written = Swift.String(json["version"] as JSON?)
            let version = written.flatMap(Version.Semantic.init(parsing:))
            guard written == nil || version != nil, role != .package || (version != nil && parts.count == 2) else {
                throw .configuration("a version is semantic, and a package from outside is named as owner/name and has one: \(json.serialize())")
            }
            self.init(name: name, sha: sha, role: role, version: version)
        }

        package var json: JSON {
            .object(
                [("name", .string(name)), ("sha", .string(sha.description)), ("role", .string(role.rawValue))]
                    + (version.map { [("version", .string($0.description))] } ?? [])
            )
        }

        package var owner: Swift.String {
            name.firstIndex(of: "/").map { Swift.String(name[..<$0]) } ?? Rule.organization
        }

        package var repository: Swift.String {
            name.firstIndex(of: "/").map { Swift.String(name[name.index(after: $0)...]) } ?? name
        }

        var key: Swift.String { role == .package ? name.lowercased() : repository.lowercased() }
    }
#endif
