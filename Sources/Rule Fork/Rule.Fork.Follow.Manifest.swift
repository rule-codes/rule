#if Command
    package import Package_Manager_Model
    internal import Rule

    extension Rule.Fork.Follow {
        package struct Manifest: Swift.Sendable, Swift.Equatable {
            package var changes: [Swift.String]

            package init(from old: Package.Manifest.Evaluation, to new: Package.Manifest.Evaluation) {
                changes = []
                if old.toolsVersion != new.toolsVersion {
                    changes.append("tools version \(old.toolsVersion): becomes \(new.toolsVersion)")
                }
                changes += Self.changes("platform", old.platforms ?? [], new.platforms ?? []) { "\($0.platform)" }
                changes += Self.changes("product", old.products, new.products) { "\($0.name)" }
                changes += Self.changes("trait", old.traits, new.traits) { $0.name }
                changes += Self.changes("dependency", old.dependencies, new.dependencies) { "\($0.identity)" }
                changes += Self.changes("target", old.targets, new.targets) { "\($0.name)" }
            }
        }
    }

    extension Rule.Fork.Follow.Manifest {
        static func changes<Part: Swift.Equatable>(
            _ kind: Swift.String,
            _ old: [Part],
            _ new: [Part],
            named name: (Part) -> Swift.String
        ) -> [Swift.String] {
            let before = Swift.Dictionary(old.map { (name($0), $0) }) { first, _ in first }
            let after = Swift.Dictionary(new.map { (name($0), $0) }) { first, _ in first }
            return Swift.Set(before.keys).union(after.keys).sorted().compactMap { key in
                guard let one = before[key] else { return "\(kind) \(key): added" }
                guard let other = after[key] else { return "\(kind) \(key): removed" }
                return one == other ? nil : "\(kind) \(key): changed"
            }
        }
    }
#endif
