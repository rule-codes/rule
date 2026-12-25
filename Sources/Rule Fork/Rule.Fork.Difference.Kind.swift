#if Command
    package import Rule

    extension Rule.Fork.Difference {
        package enum Kind: Swift.String, Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
            case target
            case compile
            case test
            case run
            case missing
            case different
            case relationship
            case added
            case spi
            case fallback
            case input
        }
    }

    extension Rule.Fork.Difference.Kind {
        package init(_ kind: Rule.Fork.Oracle.Gap.Kind) {
            switch kind {
            case .target: self = .target
            case .compile: self = .compile
            case .test: self = .test
            case .run: self = .run
            }
        }

        package init(_ kind: Rule.Fork.Surface.Gap.Kind) {
            switch kind {
            case .missing: self = .missing
            case .different: self = .different
            case .relationship: self = .relationship
            case .added: self = .added
            case .spi: self = .spi
            }
        }

        package var oracle: Swift.Bool {
            switch self {
            case .target, .compile, .test, .run: true
            case .missing, .different, .relationship, .added, .spi, .fallback, .input: false
            }
        }

        package var surface: Swift.Bool {
            switch self {
            case .missing, .different, .relationship, .added, .spi: true
            case .target, .compile, .test, .run, .fallback, .input: false
            }
        }
    }
#endif
