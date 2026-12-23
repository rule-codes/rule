#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        enum Word: Sendable, Hashable {
            case literal(Swift.String)
            case name(Swift.String)
            case mark(Swift.String)
        }
    }

    extension Rule.Sweep.Expectations.Word {
        var name: Swift.String? {
            if case .name(let text) = self { text } else { nil }
        }

        var isLiteral: Swift.Bool {
            if case .literal = self { true } else { false }
        }

        var isMark: Swift.Bool {
            if case .mark = self { true } else { false }
        }

        func hiding(_ names: Swift.Set<Swift.String>) -> Self {
            if case .name(let text) = self, names.contains(text), text.first.map({ $0.isLetter || $0 == "_" }) ?? false { .name("") } else { self }
        }
    }
#endif
