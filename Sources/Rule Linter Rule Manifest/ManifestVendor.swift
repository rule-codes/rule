package import Package

/// The endings of a publisher's domain that a standards package with no standards body spells in its name.
private let manifestDomainEndings: Swift::Set<Swift::String> = ["com", "org", "net", "io", "co", "dev", "ai", "app"]

/// A package name in the vendor form `{publisher}-{domain ending}-{document}`, which names a standards package for
/// its publisher's domain where no standards body exists: `openai-com-chat-completions` is openai.com's document
/// `chat-completions`, and its publisher's namespace is `OpenAI`.
package struct ManifestVendor: Sendable {
    /// The publisher's word, without its domain ending: `openai`.
    package let publisher: Swift::String
    /// The words of the document: `chat`, `completions`.
    package let document: [Swift::String]

    /// The vendor form of `name`, or nil when the name is not in it. One leading `swift-` is not part of the name.
    package init?(_ name: Package.Name) {
        let spelling = name.underlying.hasPrefix("swift-") ? Swift::String(name.underlying.dropFirst(6)) : name.underlying
        let words = spelling.split(separator: "-").map { Swift::String($0).lowercased() }
        guard words.count >= 3, manifestDomainEndings.contains(words[1]) else { return nil }
        self.publisher = words[0]
        self.document = Swift::Array(words.dropFirst(2))
    }
}

/// The concept a package's name claims: in the vendor form, the document's path under the publisher's namespace
/// (`openai-com-chat-completions` claims `OpenAI.Chat.Completions`); otherwise the whole name.
package func manifestConcept(of name: Package.Name) -> Package.Concept {
    ManifestVendor(name)?.concept ?? Package.Concept(name)
}

extension ManifestVendor {

    /// The concept the name claims: the document's path under the publisher's namespace, `OpenAI.Chat.Completions`.
    package var concept: Package.Concept {
        Package.Concept(type: [publisher] + document)
    }

    /// Whether `name`, a top-level type, is the publisher's namespace: `OpenAI` for `openai-com-chat-completions`.
    /// Until a publisher has a second package, its one package declares the namespace.
    package func isNamespace(_ name: Swift::String) -> Swift::Bool {
        Package.Concept(type: [name]) == Package.Concept(type: [publisher])
    }
}
