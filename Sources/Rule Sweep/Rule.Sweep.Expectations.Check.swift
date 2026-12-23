#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Check: Sendable, Hashable {
            var line: Swift.Int
            var relation: Relation
            var subject: [Word]
            var expected: [Word]
            var tolerance: Swift.Double?
            var written: [Word]
        }
    }

    extension Rule.Sweep.Expectations.Check {

        var words: [Rule.Sweep.Expectations.Word] { subject + expected }

        var root: Rule.Sweep.Expectations.Word? { written.first { $0 != .name("!") && !$0.isMark } }

        var names: Swift.Set<Swift.String> { Swift.Set(words.compactMap(\.name)) }

        var literals: Swift.Set<Rule.Sweep.Expectations.Word> { Swift.Set(words.filter(\.isLiteral)) }

        func key(hiding names: Swift.Set<Swift.String> = []) -> Key {
            Key(relation: relation, subject: subject.map { $0.hiding(names) }, expected: expected.map { $0.hiding(names) })
        }
    }
#endif
