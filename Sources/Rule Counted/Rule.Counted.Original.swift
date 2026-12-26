#if Command
    package import Rule

    extension Rule.Counted {
        package enum Original: Hashable {
            case counted(Swift.Int)
            case lacks
            case uncounted(Swift.String)
        }
    }

    extension Rule.Counted.Original {
        package static func holds(count: Swift.Int, expected: Swift.Int, original: Rule.Counted.Original?) -> Swift.Bool {
            if case .counted(let before) = original { return count <= before }
            return expected == 0 ? count == 0 : count <= expected
        }

        package var text: Swift.String {
            switch self {
            case .counted(let count): "original \(count)"
            case .lacks: "the original has no such call"
            case .uncounted(let reason): "not counted in the original: \(reason)"
            }
        }
    }
#endif
