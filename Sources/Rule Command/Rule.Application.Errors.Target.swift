import JSON
import Rule

extension Rule.Application.Errors {
    struct Target: Hashable {
        let name: Swift.String
        let below: [Swift.String]
    }
}

extension Rule.Application.Errors.Target {
    static func ordered(_ dump: JSON) -> [Self] {
        let listed = (dump["targets"].array ?? []).filter { !["plugin", "system", "binary"].contains(Swift.String($0["type"])) }
        let names = Swift.Set(listed.map { Swift.String($0["name"]) })
        var left = listed.map { target in
            let edges = (target["dependencies"].array ?? []).compactMap { ($0["byName"].array ?? $0["target"].array)?.first.map { Swift.String($0) } }
            return Self(name: Swift.String(target["name"]), below: edges.filter(names.contains))
        }
        var ordered: [Self] = []
        var placed: Swift.Set<Swift.String> = []
        while !left.isEmpty {
            let ready = left.filter { $0.below.allSatisfy(placed.contains) }
            guard !ready.isEmpty else { return ordered + left }
            ordered += ready
            placed.formUnion(ready.map(\.name))
            left.removeAll { placed.contains($0.name) }
        }
        return ordered
    }
}
