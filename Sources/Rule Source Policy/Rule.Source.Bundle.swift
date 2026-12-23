#if Command
    package import Rule

    extension Rule.Source {
        package enum Bundle: Swift.String, CaseIterable, Sendable {
            case rule
            case product
        }
    }

    extension Rule.Source.Bundle {
        package var token: Swift.String { rawValue }
    }
#endif
