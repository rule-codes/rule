#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        func raise(_ key: Swift.String, to low: Swift.Int128, _ facts: inout Rule.Trap.Facts) {
            let known = facts.ranges[key] ?? .count
            facts.ranges[key] = .init(Swift.max(known.low, low), Swift.max(known.high, low))
        }

        private func single(_ node: Rule.Trap.Node) -> Rule.Trap.Node? {
            let bare = Self.bare(node)
            guard bare.kind == "closure_expr" || bare.kind == "autoclosure_expr" else { return bare }
            if let single = bare["single_expr_body"] { return single }
            guard let elements = bare["body"]?.all("elements"), elements.count == 1 else { return nil }
            return elements[0].kind == "return_stmt" ? elements[0]["result"] : elements[0]
        }

        func interval(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Rule.Trap.Interval? {
            if let literal = Self.literal(node) { return literal }
            let bare = Self.bare(node)
            if let spelled = key(bare, facts), let known = facts.ranges[spelled] {
                return Rule.Trap.Interval.of(type: bare.type).map { known.clipped($0) } ?? known
            }
            if bare.kind == "member_ref_expr", let reference = bare.reference, let known = property(bare, reference.name, reference.usr) {
                return known
            }
            var whole = Rule.Trap.Interval.of(type: bare.type)
            if let type = whole, let known = summary(of: bare, facts)?.summary.range { whole = known.clipped(type) }
            let arguments = Self.arguments(bare)
            if Self.callee(bare)?.reference?.name == "??", arguments.count == 2,
                Self.callee(Self.bare(arguments[0]))?.reference?.name == "map",
                let mapped = Self.arguments(Self.bare(arguments[0])).first.flatMap({ single($0) }),
                let other = single(arguments[1]), let first = interval(mapped, facts), let second = interval(other, facts)
            {
                return first.joined(second)
            }
            guard let whole, let sign = Self.callee(bare)?.reference?.name else { return whole }
            if let scale = Self.scale(bare), let count = interval(arguments[0], facts), let result = count.applying("*", .exactly(scale)) { return result }
            if sign == "init", arguments.count == 1, Self.labels(bare) == [""], Rule.Trap.Interval.of(type: arguments[0].type) != nil,
                let inner = interval(arguments[0], facts), inner.within(whole)
            {
                return inner
            }
            if arguments.count == 2, ["&", "|", "^"].contains(sign), let left = interval(arguments[0], facts), let right = interval(arguments[1], facts),
                let result = left.masked(sign, right), result.within(whole)
            {
                return result
            }
            if Rule.Trap.Standard.arithmetic.contains(sign), arguments.count == 2, let left = interval(arguments[0], facts),
                let right = interval(arguments[1], facts), let result = left.applying(sign, right), result.within(whole)
            {
                return result
            }
            return whole
        }

        func learn(_ node: Rule.Trap.Node, _ truth: Swift.Bool, _ facts: inout Rule.Trap.Facts) {
            let bare = Self.bare(node)
            if bare.kind == "autoclosure_expr", let body = bare["single_expr_body"] ?? bare["body"] {
                return learn(body, truth, &facts)
            }
            for relation in told(bare, truth, facts) { facts.take(relation) }
            if !truth, bare.kind == "member_ref_expr", let member = bare.reference, member.name == "isFull", Rule.Trap.Standard.declares(member.usr),
                let span = bare["base"].flatMap({ key($0, facts) })
            {
                facts.take(.from("\(span).freeCapacity", 1))
                return
            }
            if bare.kind == "member_ref_expr", bare.reference?.name == "isEmpty", let base = bare["base"], let collection = key(base, facts) {
                if truth { facts.ranges["\(collection).count"] = .exactly(0) } else { raise("\(collection).count", to: 1, &facts) }
                return
            }
            guard let sign = Self.callee(bare)?.reference?.name else { return }
            let arguments = Self.arguments(bare)
            if truth, let range = Self.ranged(bare), let name = key(arguments[0], facts), Swift.Int128(name) == nil { return bounded(name, range, &facts) }
            if truth, sign == "hasSuffix" || sign == "hasPrefix", let text = arguments.first.flatMap({ Self.bare($0).texts["value"] }) {
                var receiver = bare["fn"]
                while let applied = receiver, Self.arguments(applied).isEmpty { receiver = applied["fn"] }
                if let base = receiver.flatMap({ Self.arguments($0).first }), let collection = key(base, facts) {
                    facts.ranges["\(collection).\(sign)"] = .exactly(Swift.Int128(text.count))
                }
                return
            }
            if sign == "!", arguments.count == 1 { return learn(arguments[0], !truth, &facts) }
            guard arguments.count == 2 else { return }
            if sign == "&&" || sign == "||" {
                guard (sign == "&&") == truth else { return }
                learn(arguments[0], truth, &facts)
                learn(arguments[1], truth, &facts)
                return
            }
            let negated = ["<": ">=", ">=": "<", ">": "<=", "<=": ">", "==": "!=", "!=": "=="]
            guard var relation = negated[sign] else { return }
            if truth { relation = sign }
            var left = arguments[0]
            var right = arguments[1]
            if Self.bare(right).kind == "nil_literal_expr" || Self.bare(left).kind == "nil_literal_expr" {
                let value = Self.bare(right).kind == "nil_literal_expr" ? left : right
                if relation == "!=", let spelled = key(value, facts) { facts.present.insert(spelled) }
                if relation == "!=" { for relation in told(value, true, facts) { facts.take(relation) } }
                return
            }
            if relation == ">" || relation == ">=" {
                swap(&left, &right)
                relation = relation == ">" ? "<" : "<="
            }
            let a = key(left, facts)
            let b = key(right, facts)
            let x = interval(left, facts)
            let y = interval(right, facts)
            switch relation {
            case "<":
                if let a, let b {
                    facts.set(a, below: b)
                    if let plus = a.lastIndex(of: "+"), let step = Swift.Int128(a[a.index(after: plus)...]), step >= 0 {
                        facts.set(Swift.String(a[..<plus]), below: b)
                    }
                }
                if let a, let x, let y, Self.literal(left) == nil { facts.ranges[a] = .init(x.low, Swift.min(x.high, Rule.Trap.Interval.sum(y.high, -1))) }
                if let b, let x, let y, Self.literal(right) == nil { facts.ranges[b] = .init(Swift.max(y.low, Rule.Trap.Interval.sum(x.low, 1)), y.high) }

            case "<=":
                if let a, let b { facts.set(a, atMost: b) }
                if let a, let x, let y, Self.literal(left) == nil { facts.ranges[a] = .init(x.low, Swift.min(x.high, y.high)) }
                if let b, let x, let y, Self.literal(right) == nil { facts.ranges[b] = .init(Swift.max(y.low, x.low), y.high) }

            case "==":
                if let a, let b {
                    facts.set(a, atMost: b)
                    facts.set(b, atMost: a)
                }
                if let a, let x, let y, Self.literal(left) == nil { facts.ranges[a] = .init(Swift.max(x.low, y.low), Swift.min(x.high, y.high)) }
                if let b, let x, let y, Self.literal(right) == nil { facts.ranges[b] = .init(Swift.max(x.low, y.low), Swift.min(x.high, y.high)) }

            default:
                if let a, let b { facts.take(.apart(a, b)) }
                for (name, own, other) in [(a, x, y), (b, y, x)] {
                    guard let name, let own, let other, other.low == other.high else { continue }
                    if own.low == other.low {
                        let next = Rule.Trap.Interval.sum(own.low, 1)
                        facts.ranges[name] = .init(next, Swift.max(own.high, next))
                    }
                }
            }
        }

        static func ranged(_ node: Rule.Trap.Node) -> Rule.Trap.Node? {
            guard callee(node)?.reference?.name == "contains", labels(node) == [""], let range = receiver(node).map(bare), range.kind == "binary_expr",
                Rule.Trap.Interval.of(type: arguments(node)[0].type) != nil, let sign = callee(range)?.reference?.name, sign == "..<" || sign == "..."
            else { return nil }
            return range
        }

        private func bounded(_ name: Swift.String, _ range: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let bounds = Self.arguments(range)
            var inside = facts
            span(range, name, &inside)
            if let known = inside.ranges[name] {
                facts.take(.from(name, known.low))
                facts.take(.upTo(name, known.high))
            }
            if let high = key(bounds[1], facts), Swift.Int128(high) == nil {
                facts.take(Self.callee(range)?.reference?.name == "..<" ? .below(name, high) : .most(name, high))
            }
            if let low = key(bounds[0], facts), Swift.Int128(low) == nil { facts.take(.most(low, name)) }
        }

        func holds(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            let bare = Self.bare(node)
            if bare.kind == "autoclosure_expr", let body = bare["single_expr_body"] ?? bare["body"] { return holds(body, facts) }
            if bare.kind == "boolean_literal_expr" { return bare.flags.contains("value") || bare.texts["value"] == "true" }
            if let needs = relations(bare, true, facts), needs.allSatisfy(facts.proves) { return true }
            guard let sign = Self.callee(bare)?.reference?.name else { return false }
            let arguments = Self.arguments(bare)
            guard arguments.count == 2 else { return false }
            if sign == "&&" { return holds(arguments[0], facts) && holds(arguments[1], facts) }
            guard let x = interval(arguments[0], facts), let y = interval(arguments[1], facts) else { return false }
            let a = key(arguments[0], facts)
            let b = key(arguments[1], facts)
            switch sign {
            case "<": return x.high < y.low || (a.flatMap { a in b.map { facts.isBelow(a, $0) } } ?? false)
            case "<=": return x.high <= y.low || (a.flatMap { a in b.map { facts.isAtMost(a, $0) } } ?? false)
            case ">": return x.low > y.high || (a.flatMap { a in b.map { facts.isBelow($0, a) } } ?? false)
            case "==": return x.low == x.high && x == y
            case "!=": return x.high < y.low || y.high < x.low
            case ">=": return x.low >= y.high || (a.flatMap { a in b.map { facts.isAtMost($0, a) } } ?? false)
            default: return false
            }
        }
    }
#endif
