package import Package

private let manifestDomainEndings: Swift::Set<Swift::String> = ["com", "org", "net", "io", "co", "dev", "ai", "app", "me"]

package struct ManifestVendor: Sendable {
    package let publisher: Swift::String
    package let document: [Swift::String]

    package init?(_ name: Package.Name) {
        let spelling = name.underlying.hasPrefix("swift-") ? Swift::String(name.underlying.dropFirst(6)) : name.underlying
        let words = spelling.split(separator: "-").map { Swift::String($0).lowercased() }
        guard words.count >= 3, manifestDomainEndings.contains(words[1]) else { return nil }
        self.publisher = words[0]
        self.document = Swift::Array(words.dropFirst(2))
    }
}

package func manifestConcept(of name: Package.Name) -> Package.Concept {
    ManifestVendor(name)?.concept ?? Package.Concept(name)
}

extension ManifestVendor {

    package var claim: [Swift::String] {
        Package.Concept(type: [publisher]) == Package.Concept(type: document) ? document : [publisher] + document
    }

    package var concept: Package.Concept {
        Package.Concept(type: claim)
    }

    package func isNamespace(_ name: Swift::String) -> Swift::Bool {
        Package.Concept(type: [name]) == Package.Concept(type: [publisher])
    }
}
