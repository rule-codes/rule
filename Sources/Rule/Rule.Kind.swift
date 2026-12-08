extension Rule {
    /// What a library is, as its repository states it with `class:` in its own `.github/metadata.yaml`. A kind is no
    /// level: where a package sits is its depth in the dependency graph, which nobody writes down.
    public enum Kind: Swift.CaseIterable, Swift.Sendable {
        /// What must exist, and what is built from it alone.
        case atom
        /// What an external document specifies: RFC, ISO, W3C, WHATWG, a vendor's.
        case standard
        /// What composes beyond that, and every opinion.
        case composition
        /// An extension of one framework that depends on no package.
        case extensions
        /// Policy, CI and tooling: `rule`, `.github`, `Issues`, `toolchain-issues`.
        case control
    }
}

extension Rule.Kind {
    /// The kind as a repository states it with `class:`.
    public var name: Swift.String {
        switch self {
        case .atom: "atom"
        case .standard: "standard"
        case .composition: "composition"
        case .extensions: "extensions"
        case .control: "control"
        }
    }

    /// The kind `name` names, or `nil` when it names none (a product, a host, a house, a film, a fork).
    public init?(name: Swift.String) {
        guard let kind = Self.allCases.first(where: { $0.name == name }) else { return nil }
        self = kind
    }

    /// The lint bundle a library of this kind lints under.
    public var bundle: Swift.String {
        switch self {
        case .atom: "primitives"
        case .standard: "standards"
        case .composition, .extensions, .control: "rule"
        }
    }
}

extension Rule.Kind {
    /// The `class:` a repository that still states the retired `layer:` and no class has. Removed once every
    /// metadata.yaml states its class.
    public static func stated(layer: Swift.String) -> Swift.String {
        switch layer {
        case "atoms", "molecules": "atom"
        case "standards": "standard"
        case "compositions": "composition"
        case "control": "control"
        default: ""
        }
    }
}
