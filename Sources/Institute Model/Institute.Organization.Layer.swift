extension Institute.Organization {
    public enum Layer: Swift.Int, Swift.CaseIterable, Swift.Comparable, Swift.Sendable {
        case atoms = 1
        case molecules
        case standards
        case compositions
        case control

        public static func < (lhs: Self, rhs: Self) -> Swift.Bool {
            lhs.rawValue < rhs.rawValue
        }
    }
}

extension Institute.Organization.Layer {
    /// The layer as a repository states it with `layer:` in its own `.github/metadata.yaml`, and as an organization's
    /// `.github` repository states it today.
    public var name: Swift.String {
        switch self {
        case .atoms: "atoms"
        case .molecules: "molecules"
        case .standards: "standards"
        case .compositions: "compositions"
        case .control: "control"
        }
    }

    /// The layer `name` names, or `nil` when it names none.
    public init?(name: Swift.String) {
        guard let layer = Self.allCases.first(where: { $0.name == name }) else { return nil }
        self = layer
    }

    /// The lint bundle a repository of this layer lints under.
    public var bundle: Swift.String {
        switch self {
        case .atoms, .molecules: "primitives"
        case .standards: "standards"
        case .compositions, .control: "institute"
        }
    }
}
