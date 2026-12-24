#if Command
    import Rule

    extension Rule.Application.Context {
        package enum Part: Swift.String, Sendable, CaseIterable {
            case texts
            case rules
        }
    }

    extension Rule.Application.Context.Part {
        static func stated(_ name: Swift.String) throws(Rule::Rule.Error) -> Self? {
            guard !name.isEmpty else { return nil }
            guard let part = Self(rawValue: name) else {
                let names = Self.allCases.map(\.rawValue).joined(separator: ", ")
                throw .configuration("--part \(name) is no part of the context; it is one of \(names)")
            }
            return part
        }
    }
#endif
