#if Command
    package import Git
    package import JSON
    package import Rule
    package import Sweep

    extension Rule.Sweep.List.Kept {
        package struct Line: Swift.Sendable {
            package let key: Swift.String
            package let repository: Rule.Repository.Slug
            package var origin: Sweep::Sweep.Result.Origin
            package let line: JSON

            package init(key: Swift.String, repository: Rule.Repository.Slug, origin: Sweep::Sweep.Result.Origin = .init(run: "", at: ""), line: JSON) {
                self.key = key
                self.repository = repository
                self.origin = origin
                self.line = line
            }
        }
    }

    extension Rule.Sweep.List.Kept.Line {
        package init(json: JSON) throws(JSON.Error) {
            guard let repository = Rule.Repository.Slug(Swift.String(json["repository"])) else { throw .missingKey("repository") }
            self.init(
                key: Swift.String(json["key"]),
                repository: repository,
                origin: try .init(json: json["origin"]),
                line: json["line"]
            )
        }

        package var json: JSON {
            .object([("key", .string(key)), ("repository", .string(repository.description)), ("origin", origin.json), ("line", line)])
        }

        package func reused(at commit: Git.Object.ID, count: Swift.String? = nil) -> JSON {
            let note = " (reused from \(origin.run) of \(origin.at): nothing it was measured on has changed)"
            return .object(
                (line.object ?? []).map { key, value -> (Swift.String, JSON) in
                    switch key {
                    case "sha": (key, .string(commit.description))
                    case "detail": (key, .string(Swift.String(value) + note))
                    case "key": (key, .string(count ?? Swift.String(value)))
                    default: (key, value)
                    }
                }
            )
        }
    }
#endif
