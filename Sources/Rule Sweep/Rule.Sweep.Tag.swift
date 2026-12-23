#if Command
    package import Git
    import JSON
    import Product_Macro
    package import Rule
    import Version

    extension Rule.Sweep {
        @Memberwise
        package struct Tag: Swift.Sendable, Swift.Hashable {
            package let name: Swift.String
            package let head: Git.Object.ID
        }
    }

    extension Rule.Sweep.Tag {
        package static func latest(in listing: Swift.String) -> Rule.Sweep.Tag? {
            let prefix = "refs/tags/"
            let peeled = "^{}"
            var commits: [Swift.String: Git.Object.ID] = [:]
            for line in listing.split(separator: "\n") {
                let fields = line.split(separator: "\t").map(Swift.String.init)
                guard fields.count == 2, fields[1].hasPrefix(prefix), let commit = Git.Object.ID(rawValue: fields[0]) else { continue }
                let name = Swift.String(fields[1].dropFirst(prefix.count))
                if name.hasSuffix(peeled) {
                    commits[Swift.String(name.dropLast(peeled.count))] = commit
                } else if commits[name] == nil {
                    commits[name] = commit
                }
            }
            let versions = commits.compactMap { name, head -> (version: Version.Semantic, tag: Self)? in
                guard let version = Version.Semantic(parsing: name), version.prerelease.isEmpty else { return nil }
                return (version, .init(name: name, head: head))
            }
            return versions.max { ($0.version, $0.tag.name) < ($1.version, $1.tag.name) }?.tag
        }

        package static func held(in readiness: Swift.String) -> [Swift.String: Rule.Sweep.Tag] {
            let document: JSON
            do throws(JSON.Error) { document = try JSON.parse(readiness) } catch { return [:] }
            var held: [Swift.String: Self] = [:]
            for row in document.array ?? document["ready"].array ?? [] {
                let name = Swift.String(row["tag"]["name"])
                guard !name.isEmpty, let head = Git.Object.ID(rawValue: Swift.String(row["tag"]["head"])) else { continue }
                held[Swift.String(row["repository"]).lowercased()] = .init(name: name, head: head)
            }
            return held
        }
    }
#endif
