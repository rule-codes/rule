#if Command
    extension Manifest.Traits {
        package struct Dependency: Sendable, Equatable {
            package let identity: Swift::String
            package let required: [Requirement]
            package let unneeded: [Swift::String]

            package init(identity: Swift::String, required: [Requirement], unneeded: [Swift::String]) {
                self.identity = identity.lowercased()
                self.required = required
                self.unneeded = unneeded
            }
        }
    }

    extension Manifest.Traits.Dependency {
        package func unmet(_ named: Swift::Set<Swift::String>) -> [Manifest.Traits.Requirement] {
            required.filter { !$0.isMet(by: named) }
        }

        package func repaired(_ named: [Swift::String]) -> [Swift::String] {
            var traits = named.filter { !unneeded.contains($0) }
            for requirement in required where !requirement.isMet(by: Swift::Set(traits)) {
                guard let first = requirement.traits.sorted().first else { continue }
                traits.append(first)
            }
            return traits
        }
    }
#endif
