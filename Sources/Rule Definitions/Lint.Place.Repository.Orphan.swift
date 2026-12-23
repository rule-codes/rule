#if Command
    public import Lint_Place

    extension Lint.Place.Repository {
        public struct Orphan: Hashable, Sendable {
            public let number: Swift::String
            public let family: Swift::String
        }

        public var orphan: Orphan? {
            guard let namespaces else { return nil }
            let held = Swift::Set(namespaces.map { $0.lowercased() })
            let words = words
            for index in words.indices.dropFirst()
            where words[index - 1].first?.isNumber == true && words[index].first?.isNumber == true {
                let family = words[..<index].joined(separator: "-")
                if !held.contains(family) { return Orphan(number: words[index], family: family) }
            }
            return nil
        }
    }
#endif
