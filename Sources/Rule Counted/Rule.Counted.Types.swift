package import Rule

extension Rule.Counted {
    package struct Types: Sendable {
        package var shapes: [Swift.String: Shape]
        package var protocols: [Swift.String: [Swift.String]]
        package var primaries: [Swift.String: [Swift.String]]
        package var conformances: [Conformance]
        package var aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)]
        package var declarations: [Declaration]
        package var modules: [Swift.String: Swift.String]
        package var values: [Swift.String: Swift.String]

        package init(
            shapes: [Swift.String: Shape] = [:],
            protocols: [Swift.String: [Swift.String]] = [:],
            primaries: [Swift.String: [Swift.String]] = [:],
            conformances: [Conformance] = [],
            aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)] = [:],
            declarations: [Declaration] = [],
            modules: [Swift.String: Swift.String] = [:],
            values: [Swift.String: Swift.String] = [:]
        ) {
            self.shapes = shapes
            self.protocols = protocols
            self.primaries = primaries
            self.conformances = conformances
            self.aliases = aliases
            self.declarations = declarations
            self.modules = modules
            self.values = values
        }
    }
}

extension Rule.Counted.Types {

    func names(_ type: Swift.String) -> Swift.Bool {
        let plain = Rule.Counted.plain(type)
        return shapes[type] != nil || shapes[plain] != nil || aliases[plain] != nil || protocols[plain] != nil
    }

    package mutating func merge(_ other: Self) {
        shapes.merge(other.shapes) { first, _ in first }
        protocols.merge(other.protocols) { first, _ in first }
        primaries.merge(other.primaries) { first, _ in first }
        conformances += other.conformances
        aliases.merge(other.aliases) { first, _ in first }
        declarations += other.declarations
        modules.merge(other.modules) { first, _ in first }
        values.merge(other.values) { first, _ in first }
    }

    package static func known(in text: Swift.String, module: Swift.String, traits: Swift.Set<Swift.String> = []) -> Self {
        var types = Rule.Counted.types(in: text)
        types.declarations = Rule.Counted.declarations(in: text, traits: traits).map { declaration in
            var declaration = declaration
            declaration.module = module
            return declaration
        }
        for owner in Swift.Set(types.declarations.compactMap(\.owner)) { types.modules[Rule.Counted.plain(owner)] = module }
        return types
    }
}
