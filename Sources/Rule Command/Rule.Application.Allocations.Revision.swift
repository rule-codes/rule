#if Command
    import JSON
    import Rule

    extension Rule.Application.Allocations {
        struct Revision: Sendable, Hashable {
            let commit: Swift.String
            let uncommitted: Swift.Bool?
        }
    }

    extension Rule.Application.Allocations.Revision {
        var text: Swift.String {
            "at \(commit)" + (uncommitted == true ? " with uncommitted changes" : "")
        }

        var fields: [(Swift.String, JSON)] {
            var fields: [(Swift.String, JSON)] = [("commit", .string(commit))]
            if let uncommitted { fields.append(("uncommitted", .bool(uncommitted))) }
            return fields
        }

        static func pinned(_ resolved: Swift.String, identity: Swift.String) -> Self? {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(resolved)
            } catch {
                return nil
            }
            for pin in document["pins"].array ?? [] where Swift.String(pin["identity"] as JSON?)?.lowercased() == identity.lowercased() {
                guard let commit = Swift.String(pin["state"]["revision"] as JSON?) else { return nil }
                return .init(commit: commit, uncommitted: nil)
            }
            return nil
        }
    }
#endif
