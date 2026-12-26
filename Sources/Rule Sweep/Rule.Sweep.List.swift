#if Command
    import Byte
    package import Git
    package import JSON
    import NIST_FIPS_180
    package import Rule
    import Sweep
    import Version

    extension Rule.Sweep {
        package struct List: Swift.Sendable, Swift.Equatable {
            package let entries: [Entry]

            package init(_ entries: [Entry]) throws(Rule.Error) {
                var names: Swift.Set<Swift.String> = []
                for entry in entries where !names.insert(entry.key).inserted {
                    throw .configuration("the list names \(entry.name) twice")
                }
                self.entries = entries.sorted { $0.name.utf8.lexicographicallyPrecedes($1.name.utf8) }
            }
        }
    }

    extension Rule.Sweep.List {
        package init(json text: Swift.String) throws(Rule.Error) {
            let document: JSON
            do throws(JSON.Error) { document = try JSON.parse(text) } catch { throw .configuration("the list is not JSON: \(error)") }
            guard let rows = document.array, !rows.isEmpty else { throw .configuration("the list names no repository") }
            var entries: [Entry] = []
            for row in rows { entries.append(try Entry(json: row)) }
            try self.init(entries)
        }

        package var text: Swift.String {
            "[\n" + entries.map { $0.json.serialize() }.joined(separator: ",\n") + "\n]\n"
        }

        package var digest: Swift.String {
            NIST.FIPS.`180`.SHA256.digest(text.utf8.map(Byte.init(_:))).hex
        }

        package static func file(_ digest: Swift.String) throws(Rule.Error) -> Swift.String {
            guard digest.utf8.count == 64, digest.allSatisfy({ $0.isHexDigit && !$0.isUppercase }) else {
                throw .configuration("\"\(digest)\" is not the digest of a list")
            }
            return "lists/\(digest).json"
        }

        package var repositories: [Entry] { entries.filter { $0.role != .package } }

        package var rows: [Swift.String] { entries.filter { $0.role == .row }.map(\.repository) }

        package var versions: [Swift.String: Swift.String] {
            Swift.Dictionary(entries.filter { $0.role == .package }.map { ($0.key, $0.sha.description) }, uniquingKeysWith: { first, _ in first })
        }

        package func replacing(_ name: Swift.String, with sha: Git.Object.ID) throws(Rule.Error) -> Self {
            guard repositories.contains(where: { $0.name == name }) else { throw .configuration("the list holds no repository \(name)") }
            return try .init(entries.map { $0.name == name ? .init(name: name, sha: sha, role: $0.role, version: $0.version) : $0 })
        }
    }

    extension Rule.Sweep.List {
        package var resolved: Swift.String {
            let pins = entries.filter { $0.role == .package }.map { entry in
                JSON.object([
                    ("identity", .string(entry.repository.lowercased())),
                    ("kind", .string("remoteSourceControl")),
                    ("location", .string("https://github.com/\(entry.name)")),
                    ("state", .object([("revision", .string(entry.sha.description)), ("version", .string(entry.version?.description ?? ""))])),
                ])
            }
            return JSON.object([("pins", .array(pins)), ("version", .number(3))]).serialize() + "\n"
        }

        package func key(of subject: Rule.Sweep.Subject, compiler: Swift.String, machine: Swift.String, check: Swift.String) -> Swift.String {
            subject.measurement(resolved: subject.outside.isEmpty ? [:] : versions, compiler: compiler, machine: machine, check: check).key
        }

        package func departure(name: Swift.String, sha: Git.Object.ID?, outside: Swift.String) -> Swift.String? {
            guard let entry = repositories.first(where: { $0.repository == name }) else { return "the list does not hold \(name)" }
            guard sha == nil || sha == entry.sha else {
                return "\(name) was measured at \(sha?.description.prefix(7) ?? ""), not at the list's \(entry.sha.description.prefix(7))"
            }
            let versions = versions
            for (package, revision) in Rule.Sweep.Stored.outside(outside).sorted(by: { $0.key < $1.key }) where revision != "unresolved" {
                guard let listed = versions[package.lowercased()] else { return "the list holds no version of \(package)" }
                guard listed == revision else { return "\(package) resolved to \(revision.prefix(7)), not to the list's \(listed.prefix(7))" }
            }
            return nil
        }

        package func held(_ line: JSON) -> JSON {
            guard Swift.String(line["state"]) != "notrun", let members = line.object,
                let departure = departure(
                    name: Swift.String(line["name"]),
                    sha: Git.Object.ID(rawValue: Swift.String(line["sha"])),
                    outside: Swift.String(line["measurement"]["outside"])
                )
            else { return line }
            return .object(
                members.map { key, value -> (Swift.String, JSON) in
                    switch key {
                    case "state": (key, .string("notrun"))
                    case "detail": (key, .string("not measured on the list: \(departure)"))
                    default: (key, value)
                    }
                }
            )
        }
    }
#endif
