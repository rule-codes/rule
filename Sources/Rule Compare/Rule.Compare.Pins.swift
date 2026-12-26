#if Command
    import Git
    import JSON
    package import Rule

    extension Rule.Compare {
        package struct Pins: Sendable, Equatable {
            package let pins: [Rule.Repository.Slug: Pin]

            package init(_ pins: [Rule.Repository.Slug: Pin]) {
                self.pins = pins
            }
        }
    }

    extension Rule.Compare.Pins {
        package init(json text: Swift.String) throws(Rule.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("Package.resolved is not JSON: \(error)")
            }
            guard let held = document["pins"].array else { throw .configuration("Package.resolved holds no pins") }
            var pins: [Rule.Repository.Slug: Pin] = [:]
            for entry in held {
                guard let location = Swift.String(entry["location"] as JSON?),
                    let revision = Swift.String(entry["state"]["revision"] as JSON?).flatMap(Git.Object.ID.init(rawValue:))
                else { continue }
                var parts = location.split(separator: "/").suffix(2).map(Swift.String.init)
                guard parts.count == 2 else { continue }
                if parts[1].hasSuffix(".git") { parts[1] = Swift.String(parts[1].dropLast(4)) }
                pins[.init(owner: parts[0].lowercased(), name: parts[1].lowercased())] = Pin(
                    checkout: parts[1],
                    revision: revision,
                    version: Swift.String(entry["state"]["version"] as JSON?)
                )
            }
            self.init(pins)
        }

        package subscript(repository: Rule.Repository.Slug) -> Pin? {
            pins[.init(owner: repository.owner.lowercased(), name: repository.name.lowercased())]
        }
    }
#endif
