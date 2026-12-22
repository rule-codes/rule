package import Rule

extension Rule.Limits {
    package struct Test: Hashable, Sendable {
        package let id: Swift.String
        package let name: Swift.String
        package let place: Place?

        package init(id: Swift.String, name: Swift.String, place: Place?) {
            self.id = id
            self.name = name
            self.place = place
        }
    }
}

extension Rule.Limits.Test {
    package var filter: Swift.String {
        "^" + id.map { #"\^$.|?*+()[]{}/"#.contains($0) ? "\\\($0)" : "\($0)" }.joined() + "$"
    }
}
