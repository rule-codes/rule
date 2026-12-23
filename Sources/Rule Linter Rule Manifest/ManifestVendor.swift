#if Command
    package import Package

    private let manifestDomainEndings: Swift::Set<Swift::String> = ["com", "org", "io", "co", "me"]

    package struct ManifestVendor: Sendable {
        package let publisher: Swift::String
        package let document: [Swift::String]

        package init?(_ name: Package.Name) {
            let words = manifestVendorWords(of: name)
            guard words.count >= 3, manifestDomainEndings.contains(words[1]) else { return nil }
            self.publisher = words[0]
            self.document = Swift::Array(words.dropFirst(2))
        }
    }

    extension ManifestVendor {

        package var claim: [Swift::String] {
            Package.Concept(type: [publisher]) == Package.Concept(type: document) ? document : [publisher] + document
        }

        package var concept: Package.Concept {
            Package.Concept(type: claim)
        }

        package static func isNamespace(_ type: Swift::String, of name: Package.Name) -> Swift::Bool {
            let words = manifestVendorWords(of: name)
            guard words.count >= 2, manifestDomainEndings.contains(words[1]) else { return false }
            return Package.Concept(type: [type]) == Package.Concept(type: [words[0]])
        }
    }

    private func manifestVendorWords(of name: Package.Name) -> [Swift::String] {
        let spelling = name.underlying.hasPrefix("swift-") ? Swift::String(name.underlying.dropFirst(6)) : name.underlying
        return spelling.split(separator: "-").map { Swift::String($0).lowercased() }
    }
#endif
