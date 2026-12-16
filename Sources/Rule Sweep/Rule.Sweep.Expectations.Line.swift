import Rule

extension Rule.Sweep.Expectations {
    struct Line: Sendable, Hashable {
        let number: Swift.Int
        let text: Swift.String
    }
}

extension Rule.Sweep.Expectations.Line {
    var key: Swift.String {
        Swift.String(text.drop { $0.isWhitespace }.reversed().drop { $0.isWhitespace }.reversed())
    }

    func holds(_ kind: Rule.Sweep.Expectations.Kind) -> Swift.Bool {
        let key = key
        guard !key.hasPrefix("//") else { return false }
        switch kind {
        case .expectation: return key.contains("#expect(") || key.contains("#require(") || key.contains("#expect {")
        case .test: return Self.token("@Test", in: key)
        case .suite: return Self.token("@Suite", in: key)
        case .disabled: return Self.token(".disabled", in: key)
        case .known: return Self.token("withKnownIssue", in: key)
        case .tolerance: return tolerance != nil
        case .reference: return false
        }
    }

    var relevant: Swift.Bool { Rule.Sweep.Expectations.Kind.allCases.contains(where: holds) }

    var tolerance: (name: Swift.String, value: Swift.Double)? {
        let key = key
        guard !key.hasPrefix("//") else { return nil }
        for name in ["absoluteTolerance:", "relativeTolerance:", "tolerance:", "accuracy:"] {
            guard let range = key.firstRange(of: name) else { continue }
            let rest = key[range.upperBound...].drop { $0 == " " }
            let literal = rest.prefix { $0.isNumber || $0 == "." || $0 == "e" || $0 == "E" || $0 == "-" || $0 == "_" }
            guard let value = Swift.Double(literal.filter { $0 != "_" }) else { return nil }
            return (name, value)
        }
        return nil
    }

    static func token(_ token: Swift.String, in text: Swift.String) -> Swift.Bool {
        var rest = text[...]
        while let range = rest.firstRange(of: token) {
            let after = rest[range.upperBound...].first
            if after.map({ !($0.isLetter || $0.isNumber || $0 == "_") }) ?? true { return true }
            rest = rest[range.upperBound...]
        }
        return false
    }
}
