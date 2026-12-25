#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        func summary(
            of node: Rule.Trap.Node,
            _ facts: Rule.Trap.Facts
        ) -> (summary: Rule.Trap.Summary, name: (Swift.String) -> Swift.String?)? {
            let bare = Self.bare(node)
            let property = bare.kind == "member_ref_expr" || bare.kind == "declref_expr"
            guard let usr = property ? bare.reference?.usr : Self.callee(bare)?.reference?.usr, let summary = index.summaries[usr] else { return nil }
            let receiver = property ? bare["base"] : Self.receiver(bare)
            let arguments = property ? [] : Self.arguments(bare)
            return (
                summary,
                { name in
                    if name == "self" { return receiver.flatMap { $0.kind == "type_expr" ? nil : self.key($0, facts) } }
                    guard let place = summary.parameters.firstIndex(of: name), place < arguments.count else { return nil }
                    return self.key(arguments[place], facts)
                }
            )
        }

        func told(_ node: Rule.Trap.Node, _ truth: Swift.Bool, _ facts: Rule.Trap.Facts) -> [Rule.Trap.Relation] {
            guard let (summary, name) = summary(of: node, facts) else { return [] }
            return (truth ? summary.gives : summary.refuted ?? []).compactMap { $0.renamed(name) }
        }

        func present(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Rule.Trap.Relation>? {
            let bare = Self.bare(node)
            if Self.exact(bare) {
                guard let type = Rule.Trap.Interval.of(type: "\(bare.type.dropLast(3))D"), let key = key(Self.arguments(bare)[0], facts) else { return nil }
                return [.from(key, type.low), .upTo(key, type.high)]
            }
            guard let (summary, name) = summary(of: bare, facts) else { return nil }
            return summary.fails ? summary.holds.flatMap { Self.renamed($0, name) } : []
        }

        static func renamed(_ relations: Swift.Set<Rule.Trap.Relation>, _ name: (Swift.String) -> Swift.String?) -> Swift.Set<Rule.Trap.Relation>? {
            let renamed = relations.compactMap { $0.renamed(name) }
            return renamed.count == relations.count ? .init(renamed) : nil
        }

        func relations(_ node: Rule.Trap.Node, _ truth: Swift.Bool, _ facts: Rule.Trap.Facts) -> Swift.Set<Rule.Trap.Relation>? {
            let bare = Self.bare(node)
            if bare.kind == "autoclosure_expr", let body = bare["single_expr_body"] ?? bare["body"] { return relations(body, truth, facts) }
            if bare.kind == "member_ref_expr", let reference = bare.reference, reference.name == "isEmpty", Rule.Trap.Standard.declares(reference.usr),
                let base = bare["base"], Self.sized(base.type), let collection = key(base, facts)
            {
                return truth ? [.upTo("\(collection).count", 0)] : [.from("\(collection).count", 1)]
            }
            if let (summary, name) = summary(of: bare, facts) {
                guard !summary.fails, let known = truth ? summary.holds : summary.refuted else { return nil }
                return Self.renamed(known, name)
            }
            guard let callee = Self.callee(bare)?.reference, Rule.Trap.Standard.declares(callee.usr) else { return nil }
            let arguments = Self.arguments(bare)
            if callee.name == "!", arguments.count == 1 { return relations(arguments[0], !truth, facts) }
            if truth, let range = Self.ranged(bare), let name = key(arguments[0], facts), let low = fixed(Self.arguments(range)[0], facts),
                let high = fixed(Self.arguments(range)[1], facts)
            {
                let first = Rule.Trap.Relation.compared("<=", low, name)
                let second = Rule.Trap.Relation.compared(Self.callee(range)?.reference?.name == "..<" ? "<" : "<=", name, high)
                return first.flatMap { first in second.map { first.union($0) } }
            }
            guard arguments.count == 2 else { return nil }
            if callee.name == "&&" || callee.name == "||" {
                guard (callee.name == "&&") == truth, let first = relations(arguments[0], truth, facts), let second = relations(arguments[1], truth, facts)
                else { return nil }
                return first.union(second)
            }
            guard Rule.Trap.Standard.comparisons.contains(callee.name), let sign = truth ? callee.name : Self.negated[callee.name],
                Rule.Trap.Interval.of(type: arguments[0].type) != nil, Rule.Trap.Interval.of(type: arguments[1].type) != nil,
                let left = fixed(arguments[0], facts), let right = fixed(arguments[1], facts)
            else { return nil }
            return Rule.Trap.Relation.compared(sign, left, right)
        }

        private func fixed(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.String? {
            if let known = interval(node, facts), known.low == known.high { return "\(known.low)" }
            return key(node, facts)
        }

        func steady(_ key: Swift.String, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            if Swift.Int128(key) != nil { return true }
            let first = Swift.String(key.prefix { $0 != "." })
            guard first == "self" ? !making : parameters.contains(first) else { return false }
            return !key.contains("()") && !key.contains("+") && !key.contains("-") && facts.untouched(key)
        }

        func steady(_ relations: Swift.Set<Rule.Trap.Relation>?, _ facts: Rule.Trap.Facts) -> Swift.Set<Rule.Trap.Relation>? {
            guard let relations, relations.allSatisfy({ $0.keys.allSatisfy { steady($0, facts) } }) else { return nil }
            return relations
        }

        mutating func conclude(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts, from before: Rule.Trap.Facts? = nil) {
            guard nested == 0 else { return }
            let bare = Self.bare(node)
            if bare.kind == "ternary_expr", let test = bare["cond_expr"], let then = bare["then_expr"], let other = bare["else_expr"] {
                for (truth, part) in [(true, then), (false, other)] {
                    var inside = facts
                    learn(test, truth, &inside)
                    inside.unless = steady(relations(test, !truth, facts), facts)
                    conclude(part, inside)
                }
                return
            }
            if bare.kind == "nil_literal_expr" { return outcomes.append(.init(absent: true, holds: facts.unless)) }
            var inside = facts
            survive(bare, &inside)
            inside.touched.formUnion(deferred)
            if bare.type.hasSuffix("SgD") || bare.type.hasSuffix("SgzD"), node.kind != "inject_into_optional" {
                outcomes.append(.init(absent: true, holds: steady(present(bare, inside), inside)))
                for relation in told(bare, true, inside) { inside.take(relation) }
            }
            var outcome = Rule.Trap.Outcome()
            outcome.range = interval(bare, inside)
            if let key = key(bare, inside), steady(key, inside) {
                outcome.key = key
                outcome.domain = domain(bare)
            }
            if let type = Rule.Trap.Interval.of(type: bare.type), let reach = reach(bare, before ?? facts), reach.covers(type), !reach.roots.isEmpty { outcome.free = reach.roots }
            if bare.kind == "boolean_literal_expr" { outcome.truth = bare.flags.contains("value") || bare.texts["value"] == "true" }
            outcome.facts = inside.relations { steady($0, inside) }
            if bare.type == "$sSbD" {
                outcome.holds = steady(relations(bare, true, inside), inside)
                outcome.refuted = steady(relations(bare, false, inside), inside)
            }
            outcomes.append(outcome)
        }

        func domain(_ node: Rule.Trap.Node) -> Rule.Trap.Interval? {
            let bare = Self.bare(node)
            if let argument = Self.converted(bare) { return domain(argument) }
            if let usr = Self.callee(bare)?.reference?.usr ?? bare.reference?.usr, let summary = index.summaries[usr], summary.key != nil {
                return summary.domain ?? argument(of: bare, summary).flatMap(domain)
            }
            return Rule.Trap.Interval.of(type: bare.type)
        }

        static func converted(_ node: Rule.Trap.Node) -> Rule.Trap.Node? {
            guard node.kind == "call_expr", let callee = callee(node)?.reference, callee.name == "init", Rule.Trap.Standard.declares(callee.usr),
                [[""], ["exactly"]].contains(labels(node)), node.type != "$ss8DurationVD"
            else { return nil }
            let argument = arguments(node)[0]
            let type = node.type.hasSuffix("SgD") ? "\(node.type.dropLast(3))D" : node.type
            guard Rule.Trap.Interval.of(type: type) != nil, Rule.Trap.Interval.of(type: argument.type) != nil else { return nil }
            return argument
        }

        func survive(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            guard node.kind == "subscript_expr", let base = node["base"], let needs = within(base, Self.arguments(node), facts) else { return }
            for relation in needs { facts.take(relation) }
        }

        func within(_ base: Rule.Trap.Node, _ arguments: [Rule.Trap.Node], _ facts: Rule.Trap.Facts) -> Swift.Set<Rule.Trap.Relation>? {
            let based = ["$sSay", "$ss15ContiguousArrayV", "$ss4SpanV", "$ss11MutableSpanV", "$sSRy", "$sSry", "$ss11InlineArrayV", "$sSWD", "$sSwD", "$ss7RawSpanV"]
            guard arguments.count == 1, arguments[0].type == "$sSiD", based.contains(where: { base.type.hasPrefix($0) }),
                let collection = key(base, facts), let place = key(arguments[0], facts), !place.contains("+"), !place.contains("-")
            else { return nil }
            if let number = Swift.Int128(place) { return number < 0 ? nil : [.from("\(collection).count", number + 1)] }
            return [.from(place, 0), .below(place, "\(collection).count")]
        }

        func vanished(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            guard let carried = carried(node, facts), carried.summary.fails, carried.summary.holds != nil, let domain = domain(node),
                let range = carried.summary.range, !domain.within(range)
            else { return nil }
            return open(carried.argument, facts)
        }

        func carried(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> (summary: Rule.Trap.Summary, argument: Rule.Trap.Node)? {
            let bare = Self.bare(node)
            guard let (summary, _) = summary(of: bare, facts), summary.key != nil else { return nil }
            return argument(of: bare, summary).map { (summary, $0) }
        }

        private func argument(of bare: Rule.Trap.Node, _ summary: Rule.Trap.Summary) -> Rule.Trap.Node? {
            guard let key = summary.key else { return nil }
            return argument(of: bare, named: Swift.String(key.prefix { $0 != "." }), summary)
        }

        func argument(of bare: Rule.Trap.Node, named first: Swift.String, _ summary: Rule.Trap.Summary) -> Rule.Trap.Node? {
            if first == "self" { return bare["base"] ?? Self.receiver(bare) }
            let arguments = Self.arguments(bare)
            guard let place = summary.parameters.firstIndex(of: first), place < arguments.count else { return nil }
            return arguments[place]
        }

        func counts(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            index.numeric(node.type) || (carried(node, facts).map { counts($0.argument, facts) } ?? false)
        }
    }
#endif
