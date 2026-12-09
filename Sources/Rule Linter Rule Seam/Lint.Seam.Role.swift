package import Lint

extension Lint.Seam {

    package enum Role {}
}

extension Lint.Seam.Role {

    package static let root: Swift::Set<Swift::String> = [
        "Words", "View", "SQL", "Schema", "API", "Remote", "Store", "HTML", "Site", "MCP", "Command", "Dependency", "Feature",
        "Test Support",
    ]

    /// Root roles that compile without a leaf's heavy dependency and never belong in a leaf (R3, L8).
    package static let rootOnly: Swift::Set<Swift::String> = [
        "Words", "View", "SQL", "Schema", "API", "Remote", "Store", "HTML", "Site", "MCP", "Dependency", "Feature",
    ]

    /// Product roles that never belong in a host repository (R6, L8).
    package static let hostForbidden: Swift::Set<Swift::String> = rootOnly.union(["SwiftUI", "Intents", "App"])

    /// Behavior, persistence and UI roles that never belong in an instance repository (R9, L8).
    package static let instanceForbidden: Swift::Set<Swift::String> = [
        "SQL", "Schema", "Store", "HTML", "Site", "API", "Remote", "MCP", "Feature", "SwiftUI", "Intents", "App", "Server",
    ]

    package static let leaf: Swift::Set<Swift::String> = ["SwiftUI", "Intents", "App", "Server"]

    package static let heavy: Swift::Set<Swift::String> = [
        "SQLite", "Postgres", "PostgreSQL", "GRDB", "AppKit", "UIKit", "WebKit", "CloudKit",
    ]

    package static let retired: Swift::Set<Swift::String> = ["Live", "Core"]

    package static let leaves: Swift::Set<Swift::String> = ["app", "server", "film", "cli"]

    /// Whether the package is a leaf (R3): a package nested in the repository's root, or one that builds on its root
    /// by the path `..`.
    package static func isLeaf(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
        manifest.nested || manifest.packages.contains { $0.path == ".." || $0.path == "../" }
    }

    /// The product a manifest belongs to, in words: its name without the leaf words it ends in (`-app`, `-server`,
    /// `-film`, `-cli`), or an instance's code and its product's name.
    package static func product(of manifest: Lint.Seam.Manifest) -> Swift::String? {
        guard let name = manifest.name else { return nil }
        if let instance = instance(of: manifest) {
            let code = instance.code.count <= 3 ? instance.code.uppercased() : instance.code.prefix(1).uppercased() + instance.code.dropFirst()
            return code + " " + words(of: instance.product).joined(separator: " ")
        }
        var words = words(of: name)
        while words.count > 1, let last = words.last, leaves.contains(last.lowercased()) { words.removeLast() }
        guard !words.isEmpty else { return nil }
        return words.joined(separator: " ")
    }

    static func words(of name: Swift::String) -> [Swift::String] {
        var words = name.split(whereSeparator: { $0 == "-" || $0 == "." || $0 == "_" }).map(Swift::String.init)
        if words.first == "swift" { words.removeFirst() }
        return words.map { $0.prefix(1).uppercased() + $0.dropFirst() }
    }

    package static func instance(of manifest: Lint.Seam.Manifest) -> (code: Swift::String, product: Swift::String)? {
        let identities = Swift::Set(manifest.packages.map(\.identity))
        let names = [manifest.name].compactMap(\.self) + manifest.packages.filter { $0.path != nil }.map(\.identity)
        for name in names {
            guard let dot = name.firstIndex(of: ".") else { continue }
            let product = Swift::String(name[name.index(after: dot)...])
            if identities.contains(product), dot != name.startIndex { return (Swift::String(name[..<dot]), product) }
        }
        return nil
    }

    package static func isHost(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
        manifest.name?.hasSuffix("-host") == true
    }

    package static func role(of target: Swift::String, product: Swift::String) -> Swift::String? {
        if target == product { return "" }
        guard target.hasPrefix(product + " ") else { return nil }
        return Swift::String(target.dropFirst(product.count + 1))
    }

    package static func isFeature(_ role: Swift::String) -> Swift::Bool { role == "Feature" || role.hasSuffix(" Feature") }

    package static func isView(_ role: Swift::String) -> Swift::Bool { role == "SwiftUI" || role.hasSuffix(" SwiftUI") }

    package static func isAdapter(_ role: Swift::String) -> Swift::Bool {
        !role.isEmpty && !root.contains(role) && !leaf.contains(role) && !isFeature(role) && !isView(role)
    }
}

extension Lint.Seam.Role {

    package static let forbidden: [Swift::String] = [
        "Test Support", "Store", "Feature", "SwiftUI", "SQL", "Schema", "SQLite", "Live", "App", "Server",
        "HTML", "Site", "MCP", "Command", "Dependency", "Intents", "PostgreSQL", "Postgres", "GRDB", "WebKit",
        "CloudKit", "AppKit", "UIKit",
    ]

    /// Whether `module` is the Composable Architecture or its bridge: a state library other than rule.codes'
    /// `feature`.
    package static func isStateLibrary(_ module: Swift::String) -> Swift::Bool {
        module.hasPrefix("ComposableArchitecture") || module.hasPrefix("Interface_ComposableArchitecture")
    }

    /// The organizations whose packages are libraries: rule.codes and its thin forks.
    package static let libraries: Swift::Set<Swift::String> = ["rule-codes", "rule-consortium"]

    /// Whether the package `identity` that `manifest` names is a library: one of rule.codes' organizations, or a
    /// pre-rule.codes library, whose name starts with `swift-`.
    package static func isLibrary(_ identity: Swift::String, in manifest: Lint.Seam.Manifest) -> Swift::Bool {
        if identity.hasPrefix("swift-") { return true }
        guard let url = manifest.packages.first(where: { $0.identity == identity })?.url else { return false }
        let parts = url.split(separator: "/").map(Swift::String.init)
        guard let host = parts.firstIndex(where: { $0.hasSuffix("github.com") }), host + 1 < parts.count else {
            return false
        }
        return libraries.contains(parts[host + 1].lowercased())
    }
}
