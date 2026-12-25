#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        func reaches(_ node: Rule.Trap.Node, _ truth: Swift.Bool, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            let bare = Self.bare(node)
            if bare.kind == "autoclosure_expr", let body = bare["single_expr_body"] ?? bare["body"] { return reaches(body, truth, facts) }
            if bare.type == "$sSbD", let open = open(bare, facts) { return open }
            if truth, let roots = overflowing(bare, facts) { return roots }
            if bare.kind == "member_ref_expr", let reference = bare.reference, reference.name == "isEmpty", let base = bare["base"] {
                return Rule.Trap.Standard.declares(reference.usr) ? empty(base, facts, truth) : nil
            }
            guard let callee = Self.callee(bare)?.reference else { return nil }
            let arguments = Self.arguments(bare)
            if let range = Self.ranged(bare), Self.arguments(range).allSatisfy(Self.constant) { return open(arguments[0], facts) }
            if callee.name == "!", arguments.count == 1 { return reaches(arguments[0], !truth, facts) }
            if arguments.count == 2, callee.name == "&&" || callee.name == "||" {
                let first = reaches(arguments[0], truth, facts)
                let second = reaches(arguments[1], truth, facts)
                guard (callee.name == "&&") == truth else { return first ?? second }
                guard let first, let second, first.isDisjoint(with: second) else { return nil }
                return first.union(second)
            }
            if arguments.count == 2, Rule.Trap.Standard.comparisons.contains(callee.name) {
                return compared(callee.name, arguments[0], arguments[1], truth, facts)
            }
            guard Rule.Trap.Standard.declares(callee.usr), bare.type == "$sSbD" else { return nil }
            var roots: Swift.Set<Swift.String> = []
            for part in (Self.receiver(bare).map { [$0] } ?? []) + arguments
            where part.kind != "type_expr" && part.kind != "default_argument_expr" && !Self.constant(part) {
                guard let open = open(part, facts) else { return nil }
                roots.formUnion(open)
            }
            return roots.isEmpty ? nil : roots
        }

        static func constant(_ node: Rule.Trap.Node) -> Swift.Bool {
            let kind = bare(node).kind
            return kind.hasSuffix("literal_expr") && kind != "interpolated_string_literal_expr"
        }

        func empty(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts, _ truth: Swift.Bool = true) -> Swift.Set<Swift.String>? {
            if let open = open(node, facts) { return open }
            let bare = Self.bare(node)
            guard truth, bare.kind == "member_ref_expr", let base = bare["base"], Self.isSelf(base), !making, !hidden,
                let reference = bare.reference, index.empty.contains(reference.usr)
            else { return nil }
            let key = "self.\(reference.name)"
            guard limit(key, facts).untouched, writable == key || !changing.contains(key), !changing.contains("self") else { return nil }
            return ["self"]
        }

        func compared(
            _ sign: Swift.String,
            _ left: Rule.Trap.Node,
            _ right: Rule.Trap.Node,
            _ truth: Swift.Bool,
            _ facts: Rule.Trap.Facts
        ) -> Swift.Set<Swift.String>? {
            var relation = truth ? sign : Self.negated[sign] ?? sign
            var left = left
            var right = right
            for (value, other) in [(left, right), (right, left)] where Self.bare(other).kind == "nil_literal_expr" { return open(value, facts) }
            if relation == ">" || relation == ">=" {
                swap(&left, &right)
                relation = relation == ">" ? "<" : "<="
            }
            let shared = !mentions(left, facts).isDisjoint(with: mentions(right, facts))
            guard Rule.Trap.Interval.of(type: left.type) != nil, Rule.Trap.Interval.of(type: right.type) != nil else {
                let first = open(left, facts)
                let second = open(right, facts)
                if let first, let second { return first.isDisjoint(with: second) ? first.union(second) : nil }
                if relation == "==" || relation == "!=" { return Self.constant(right) ? first : Self.constant(left) ? second : nil }
                return shared ? nil : second
            }
            let first = reach(left, facts)
            let second = reach(right, facts)
            func apart(_ low: Swift.Int128, _ high: Swift.Int128) -> Swift.Bool { relation == "<" ? low < high : low <= high }
            let separate = first.flatMap { one in second.map { one.roots.isDisjoint(with: $0.roots) } } ?? false
            let both = (first?.roots ?? []).union(second?.roots ?? [])
            switch relation {
            case "<", "<=":
                if separate, let low = first?.low, let high = second?.high, apart(low, high) { return both }
                if shared { return nil }
                if let first, let low = first.low, let y = interval(right, facts), apart(low, y.low) { return first.roots }
                if let second, let high = second.high, let x = interval(left, facts), apart(x.high, high) { return second.roots }
                return nil

            case "==":
                guard separate, let first, let second else { return nil }
                if let value = second.low, value == second.high { return first.holds(value) ? both : nil }
                if let value = first.low, value == first.high { return second.holds(value) ? both : nil }
                return both

            default:
                if shared { return nil }
                if let first, let second, first.exact, second.exact { return first.low == second.low ? nil : both }
                return [first, second].compactMap { $0 }.first { reach in
                    reach.low.flatMap { low in reach.high.map { low < $0 } } ?? false
                }?.roots
            }
        }

        static var negated: [Swift.String: Swift.String] {
            ["<": ">=", ">=": "<", ">": "<=", "<=": ">", "==": "!=", "!=": "=="]
        }

        func narrow(_ node: Rule.Trap.Node, _ truth: Swift.Bool?, _ facts: inout Rule.Trap.Facts) {
            let bare = Self.bare(node)
            if bare.kind == "autoclosure_expr", let body = bare["single_expr_body"] ?? bare["body"] { return narrow(body, truth, &facts) }
            guard let truth, let sign = Self.callee(bare)?.reference?.name else { return test(bare, &facts) }
            let arguments = Self.arguments(bare)
            if sign == "!", arguments.count == 1 { return narrow(arguments[0], !truth, &facts) }
            guard arguments.count == 2 else { return test(bare, &facts) }
            if sign == "&&" || sign == "||" {
                let known = (sign == "&&") == truth ? truth : nil
                narrow(arguments[0], known, &facts)
                narrow(arguments[1], known, &facts)
                return
            }
            if (sign == "!=") == truth, sign == "==" || sign == "!=", Self.constant(arguments[0]) || Self.constant(arguments[1]),
                Rule.Trap.Interval.of(type: arguments[0].type) != nil
            {
                return
            }
            let below = ["<": true, "<=": true, ">": false, ">=": false]
            guard let less = below[sign].map({ $0 == truth }) else { return test(bare, &facts) }
            for (side, high) in [(arguments[0], less), (arguments[1], !less)] { cap(side, high, &facts) }
        }

        private func cap(_ side: Rule.Trap.Node, _ high: Swift.Bool, _ facts: inout Rule.Trap.Facts) {
            let bare = Self.bare(side)
            var name = source(side, facts)?.key
            if bare.kind == "declref_expr", let own = bare.reference?.name, facts.made[own] != nil || facts.reaches[own] != nil { name = own }
            if bare.kind == "member_ref_expr", bare.reference?.name == "count", let base = bare["base"], let outer = source(base, facts) {
                name = "\(outer.key).count"
                facts.limits[outer.key, default: .init()].step = true
            }
            guard let name else { return test(side, &facts) }
            var limit = facts.limits[name] ?? .init()
            if facts.made[name] != nil { test(side, &facts) }
            if high { limit.high = true } else { limit.low = true }
            facts.limits[name] = limit
        }

        func enter(_ node: Rule.Trap.Node, _ truth: Swift.Bool, from before: Rule.Trap.Facts, _ facts: inout Rule.Trap.Facts) {
            guard let path = facts.path, let roots = reaches(node, truth, before), path.isDisjoint(with: roots) else {
                facts.path = nil
                return
            }
            facts.path = path.union(roots)
        }

        func outside(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            let bare = Self.bare(node)
            if let reach = reach(bare, facts) {
                return (reach.low ?? 0) < 0 || (reach.high ?? 0) > Rule.Trap.Interval.bound ? reach.roots : nil
            }
            if let sign = Self.callee(bare)?.reference, Rule.Trap.Standard.declares(sign.usr), sign.name == "..<" || sign.name == "..." {
                return Self.arguments(bare).lazy.compactMap { outside($0, facts) }.first
            }
            return Rule.Trap.Interval.of(type: bare.type) == nil ? open(bare, facts) : nil
        }

        func missing(_ base: Rule.Trap.Node, _ argument: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let roots = outside(argument, facts) { return roots }
            guard let empty = empty(base, facts), let reach = reach(argument, facts), reach.low != nil || reach.high != nil,
                reach.roots.isDisjoint(with: empty)
            else { return nil }
            return empty.union(reach.roots)
        }

        func number(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let open = open(node, facts) { return open }
            let bare = Self.bare(node)
            guard let sign = Self.callee(bare)?.reference, Rule.Trap.Standard.declares(sign.usr), ["+", "-", "*", "/"].contains(sign.name)
            else { return nil }
            let arguments = Self.arguments(bare)
            guard arguments.count == 2 else { return nil }
            return [(arguments[0], arguments[1]), (arguments[1], arguments[0])].lazy.compactMap { value, other in
                Self.constant(other) ? number(value, facts) : nil
            }.first
        }

        func opened(_ parts: [Rule.Trap.Node], _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            var roots: Swift.Set<Swift.String> = []
            for part in parts {
                guard let open = open(part, facts) else { return nil }
                roots.formUnion(open)
            }
            return roots.isEmpty ? nil : roots
        }

        static func abstract(_ type: Swift.String) -> Swift.Bool {
            guard type.hasPrefix("$s") else { return false }
            var name = type.dropFirst(2)
            if name.hasSuffix("D") { name = name.dropLast() }
            if name.hasSuffix("Qzz") || name.hasSuffix("Qzm") { name = name.dropLast() }
            if name.hasSuffix("Qz") { return !name.contains("G") }
            while let last = name.last, last == "D" || last == "z" || last == "m" { name = name.dropLast() }
            if name == "x" || name.hasSuffix("_p") { return true }
            if name.hasPrefix("q"), name.dropFirst().allSatisfy({ $0 == "d" || $0 == "_" || $0.isNumber }) { return true }
            return !name.contains("G") && (name.hasSuffix("Qz") || name.hasSuffix("Qy_") || name.hasSuffix("QzXx"))
        }
    }
#endif
