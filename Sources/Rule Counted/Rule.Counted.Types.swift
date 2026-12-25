#if Command
    import Product_Macro
    package import Rule

    extension Rule.Counted {
        @Memberwise
        package struct Types: Sendable {
            package var shapes: [Swift.String: Shape] = [:]
            package var protocols: [Swift.String: [Swift.String]] = [:]
            package var primaries: [Swift.String: [Swift.String]] = [:]
            package var conformances: [Conformance] = []
            package var aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)] = [:]
            package var generic: [Swift.String: [Swift.String]] = [:]
            package var declarations: [Declaration] = []
            package var modules: [Swift.String: Swift.String] = [:]
            package var values: [Swift.String: Swift.String] = [:]
            package var shadowing: [Swift.String: Swift.String] = [:]
        }
    }

    extension Rule.Counted.Types {

        func names(_ type: Swift.String) -> Swift.Bool {
            let plain = Rule.Counted.plain(type)
            return shapes[type] != nil || shapes[plain] != nil || aliases[plain] != nil || protocols[plain] != nil
        }

        package func canonical(_ key: Swift.String) -> Swift.String {
            guard !key.contains("<") else { return key }
            var components = key.split(separator: ".").map(Swift.String.init)
            for _ in 0..<8 {
                guard let (count, target) = namespace(of: components) else { break }
                components = target + components.dropFirst(count)
            }
            return components.joined(separator: ".")
        }

        private func namespace(of components: [Swift.String]) -> (Swift.Int, [Swift.String])? {
            for count in components.indices.map({ $0 + 1 }) {
                let path = components.prefix(count).joined(separator: ".")
                guard shapes[path] == nil, let alias = aliases[Rule.Counted.plain(path)] else { continue }
                let target = Rule.Counted.unqualified(alias.type)
                guard target.allSatisfy({ $0.isLetter || $0.isNumber || "_.`".contains($0) }) else { continue }
                let plain = Rule.Counted.plain(target)
                let own = Rule.Counted.plain(path)
                guard plain != own, !plain.hasSuffix(".\(own)"), !plain.hasPrefix("\(own).") else { continue }
                var scope = alias.scope.map { Rule.Counted.unqualified($0).split(separator: ".").map(Swift.String.init) } ?? []
                while !scope.isEmpty, !names("\(scope.joined(separator: ".")).\(target.prefix { $0 != "." })") { scope.removeLast() }
                return (count, scope + target.split(separator: ".").map(Swift.String.init))
            }
            return nil
        }

        package mutating func merge(_ other: Self) {
            shapes.merge(other.shapes) { first, _ in first }
            protocols.merge(other.protocols) { first, _ in first }
            primaries.merge(other.primaries) { first, _ in first }
            conformances += other.conformances
            aliases.merge(other.aliases) { first, _ in first }
            generic.merge(other.generic) { first, _ in first }
            declarations += other.declarations
            modules.merge(other.modules) { first, _ in first }
            values.merge(other.values) { first, _ in first }
            shadowing.merge(other.shadowing) { first, _ in first }
        }

        package static func shadowing(in text: Swift.String, module: Swift.String) -> [Swift.String: Swift.String] {
            let names = Rule.Counted.standardNames.intersection(Rule.Counted.types(in: text).shapes.keys)
            return Swift.Dictionary(uniqueKeysWithValues: names.map { ($0, module) })
        }

        package static func known(in text: Swift.String, module: Swift.String, traits: Swift.Set<Swift.String> = []) -> Self {
            var types = Rule.Counted.types(in: text)
            let ungated = Swift.Set(Rule.Counted.declarations(in: text))
            types.declarations = Rule.Counted.declarations(in: text, traits: traits).map { declaration in
                var declaration = declaration
                declaration.isGated = !ungated.contains(declaration)
                declaration.module = module
                return declaration
            }
            for owner in Swift.Set(types.declarations.compactMap(\.owner)) { types.modules[Rule.Counted.plain(owner)] = module }
            return types
        }
    }
#endif
