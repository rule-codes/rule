internal import Institute_Linter_Rule_Manifest
package import Lint
internal import Linter_Rule_Scope

/// Where a source file sits in a product: its target, whether that target is a test target, whether its package is a
/// leaf (a package nested in the product's repository), and the target's role.
package struct ProductPlace: Sendable {
    package let target: Swift::String
    package let test: Swift::Bool
    package let leaf: Swift::Bool
    /// Whether the target is the primary target of its package, the one named for the product.
    package let primary: Swift::Bool
}

extension ProductPlace {
    /// The roles of a core target besides the primary one: `<Product> Words`, `View`, `SQL`, `Schema`, `API`,
    /// `Remote`.
    package static let coreRoles: Swift::Set<Swift::String> = ["Words", "View", "SQL", "Schema", "API", "Remote"]

    /// The roles of an app leaf's UI targets: `<Product> SwiftUI`, `App`, `Intents`.
    package static let interfaceRoles: Swift::Set<Swift::String> = ["SwiftUI", "App", "Intents"]

    /// The place of `source`, or `nil` when it is in no target: a manifest, a host, a script.
    package init?(_ source: borrowing Lint.Source.Parsed) {
        let components = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true)
            .filter { $0 != "." }.map(Swift::String.init)
        guard let anchor = components.dropLast().firstIndex(where: { $0 == "Sources" || $0 == "Tests" }),
            anchor + 1 < components.count - 1
        else { return nil }
        self.target = components[anchor + 1]
        self.test = components[anchor] == "Tests"
        var root = Lint.Scope.File.root(of: source)
        if anchor > 0, let base = root { root = base + "/" + components[..<anchor].joined(separator: "/") }
        let manifest = root.flatMap { Lint.Scope.File.text(at: $0 + "/Package.swift") }
        self.leaf = anchor > 0 || (manifest?.contains("path: \"..\"") ?? false)
        self.primary = root.flatMap { ManifestPackageSources.of(root: $0) }?.graph.primaryTarget?.name == target
    }

    /// The last word of the target's name: its role.
    package var role: Swift::String {
        target.split(separator: " ").last.map(Swift::String.init) ?? target
    }

    /// A core target of a root: the primary target, `Words`, `View`, `SQL`, `Schema`, `API` or `Remote`. A use case
    /// target is core too, and is not told apart by its name.
    package var core: Swift::Bool {
        !leaf && !test && (primary || Self.coreRoles.contains(role))
    }

    /// An app leaf's UI target or one of its tests: `SwiftUI`, `App`, `Intents`.
    package var interface: Swift::Bool {
        let words = target.split(separator: " ").map(Swift::String.init)
        let subject = test && words.last == "Tests" ? words.dropLast() : words[...]
        return subject.last.map(Self.interfaceRoles.contains) ?? false
    }

    /// The roles of a product's targets that are not adapters: the core, the implementations named for their part,
    /// the app leaf's UI targets and the support of tests.
    package static let nonAdapterRoles: Swift::Set<Swift::String> = coreRoles.union(interfaceRoles).union([
        "Store", "Feature", "Dependency", "HTML", "Site", "MCP", "Command", "Support", "Integration", "Server",
    ])

    /// An adapter target: one that is not a test target, not the primary target, and has no other role of a product.
    /// Its name names what it adapts (`Census Power`, `Census Keyboard`).
    package var adapter: Swift::Bool {
        !test && !primary && target.contains(" ") && !Self.nonAdapterRoles.contains(role)
    }

    /// A target of a root that ships: not a test target and not in a leaf.
    package var shippedRoot: Swift::Bool { !leaf && !test }
}
