#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        mutating func writing<Value>(_ node: Rule.Trap.Node, _ body: (Self) -> Value?) -> Value? {
            writable = sole(node)
            defer { writable = nil }
            return body(self)
        }

        mutating func pass(
            _ node: Rule.Trap.Node,
            _ name: Swift.String,
            _ callees: [Swift.String],
            _ arguments: [Rule.Trap.Node],
            _ receiver: Rule.Trap.Node?,
            _ facts: Rule.Trap.Facts,
            _ start: Swift.Int,
            _ end: Swift.Int,
            stores: Swift.Bool = false
        ) {
            if callees.contains(where: index.bodied.contains) { check(arguments, receiver, facts) }
            var call = Rule.Trap.Found(kind: .call, start: start, end: end, reason: name, callees: callees, passed: passes(node))
            call.expanded = node.expanded
            if !caught {
                call.given = arguments.map { whole($0, facts) }
                if let receiver, receiver.kind != "type_expr" {
                    let own = Self.isSelf(receiver) && !making && !changing.contains("self") && limit("self", facts).untouched
                    call.receiver = own ? "self" : open(receiver, facts)?.first
                }
                call.tested = tested(facts)
                call.shown = []
            }
            call.needs = needs(callees, arguments, receiver, facts, stores: stores)
            call.entry = callees.count == 1 ? entry(callees[0], arguments, receiver, facts) : nil
            if capturing, !stores, callees.count == 1, call.needs != [], index.bodied.contains(callees[0]) { call.values = values(callees[0], arguments, receiver, facts) }
            call.idle = arguments.allSatisfy { ["default_argument_expr", "type_expr", "dot_self_expr"].contains($0.kind) } && receiver.map { $0.kind == "type_expr" } ?? true
            call.handed = handsOn(arguments, receiver, facts)
            calls.append(call)
        }

        mutating func meet(_ node: Rule.Trap.Node, _ usr: Swift.String, _ arguments: [Rule.Trap.Node], _ receiver: Rule.Trap.Node?, _ facts: Rule.Trap.Facts) {
            guard !arguments.allSatisfy({ $0.kind == "default_argument_expr" }), let start = node.start, let end = node.end else { return }
            let known = index.conformers(of: usr)
            guard !known.isEmpty else { return }
            pass(node, index.declarations[usr]?.name ?? "", known, arguments, receiver, facts, start, end)
            calls[calls.count - 1].shown = nil
            calls[calls.count - 1].vague = true
        }

        private mutating func check(_ arguments: [Rule.Trap.Node], _ receiver: Rule.Trap.Node?, _ facts: Rule.Trap.Facts) {
            guard !capped.isEmpty, (arguments + (receiver.map { [$0] } ?? [])).contains(where: Self.isSelf) else { return }
            check(facts)
        }

        private func needs(
            _ callees: [Swift.String],
            _ arguments: [Rule.Trap.Node],
            _ receiver: Rule.Trap.Node?,
            _ facts: Rule.Trap.Facts,
            stores: Swift.Bool
        ) -> Swift.Set<Rule.Trap.Relation>? {
            var needs: Swift.Set<Rule.Trap.Relation> = []
            for usr in callees where index.bodied.contains(usr) {
                guard let summary = index.summaries[stores ? "set \(usr)" : usr], let asked = summary.needs else { return nil }
                for relation in asked {
                    let named = relation.renamed { name in
                        if name == "self" { return receiver.flatMap { $0.kind == "type_expr" ? nil : key($0, facts) } }
                        guard let place = summary.parameters.firstIndex(of: name), place < arguments.count else { return nil }
                        if let literal = Self.literal(arguments[place]) { return "\(literal.low)" }
                        return key(arguments[place], facts)
                    }
                    if let named, facts.proves(named) { continue }
                    if case .from(let name, let bound) = relation, let place = summary.parameters.firstIndex(of: name), place < arguments.count,
                        let known = interval(arguments[place], facts), known.low >= bound
                    {
                        continue
                    }
                    if case .upTo(let name, let bound) = relation, let place = summary.parameters.firstIndex(of: name), place < arguments.count,
                        let known = interval(arguments[place], facts), known.high <= bound
                    {
                        continue
                    }
                    guard let named, steady([named], facts) != nil else { return nil }
                    needs.insert(named)
                }
            }
            return needs
        }

        private func tested(_ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String> {
            .init(
                facts.limits.filter { !$0.value.untouched }.map { key, _ in
                    let first = Swift.String(key.prefix { $0 != "." })
                    return facts.open[first].map { "\($0)\(key.dropFirst(first.count))" } ?? key
                }
            )
        }

        func handed(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            let bare = Self.bare(node)
            if ["bind_optional_expr", "optional_evaluation_expr", "force_value_expr"].contains(bare.kind), let inner = bare["sub_expr"] {
                return handed(inner, facts)
            }
            if bare.kind == "declref_expr", let name = bare.reference?.name {
                if facts.open[name] != nil { return [] }
                return facts.made[name].flatMap { handed($0, facts) }
            }
            return bare.kind == "member_ref_expr" && index.handed.contains(bare.reference?.usr ?? "") ? [] : nil
        }

        static func requirement(_ usr: Swift.String) -> Swift.Bool {
            guard usr.hasPrefix("s:") else { return false }
            let name = usr.dropFirst(2)
            let short = [
                "SQ", "SH", "SL", "SB", "SF", "SG", "SK", "SM", "Sk", "Sl", "Sm", "ST", "St", "SU", "Sz", "SZ", "Sj", "Sx", "SX", "SY", "SE",
                "Se", "Sci", "ScI",
            ]
            if let code = short.first(where: { name.hasPrefix($0) }) {
                let rest = name.dropFirst(code.count)
                return !rest.hasPrefix("s") && !rest.hasPrefix("10Foundation")
            }
            guard name.hasPrefix("s"), let first = name.dropFirst().first, first.isNumber else { return false }
            let digits = name.dropFirst().prefix { $0.isNumber }
            guard let length = Swift.Int(digits), length <= name.count else { return false }
            let rest = name.dropFirst(1 + digits.count + length)
            return rest.hasPrefix("P") && !rest.hasPrefix("PsE")
        }

        func broken(_ condition: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let roots = reaches(condition, false, facts) { return roots }
            let bare = Self.bare(condition)
            guard facts.path != nil else { return nil }
            if Self.callee(bare)?.reference?.name == "!", let inner = Self.arguments(bare).first { return broken(inner, facts) }
            if bare.kind == "subscript_expr", index.declarations[bare.reference?.usr ?? ""] != nil {
                return Self.arguments(bare).lazy.compactMap { open($0, facts) }.first
            }
            guard let callee = Self.callee(bare)?.reference, !Rule.Trap.Standard.declares(callee.usr) else { return nil }
            let arguments = Self.arguments(bare) + (Self.receiver(bare).map { [$0] } ?? [])
            return arguments.lazy.compactMap { open($0, facts) }.first
        }

        func crossed(_ low: Rule.Trap.Node, _ high: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            compared("<", high, low, true, facts)
        }

        func lowest(_ node: Rule.Trap.Node, _ type: Rule.Trap.Interval, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            reach(node, facts).flatMap { $0.low == type.low ? $0.roots : nil }
        }

        func negative(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            reach(node, facts).flatMap { ($0.low ?? 0) < 0 ? $0.roots : nil }
        }

        func overflow(
            _ sign: Swift.String,
            _ left: Rule.Trap.Node,
            _ right: Rule.Trap.Node,
            _ type: Rule.Trap.Interval?,
            _ facts: Rule.Trap.Facts
        ) -> Swift.Set<Swift.String>? {
            let keys = mentions(left, facts).union(mentions(right, facts))
            let second = reach(right, facts)
            if sign == "/" || sign == "%" { return second.flatMap { $0.low != nil && $0.high != nil && $0.holds(0) ? $0.roots : nil } }
            guard let type, !keys.contains(where: { limit($0, facts).step }) else { return nil }
            let first = reach(left, facts)
            guard let first, let second else { return nil }
            if first.covers(type), first.roots.isDisjoint(with: second.roots), sign == "+" || sign == "-", (second.high ?? 0) > 0 || (second.low ?? 0) < 0 {
                return first.roots.union(second.roots)
            }
            if sign != "-" || type.low < 0, first.covers(type), second.covers(type), first.roots.isDisjoint(with: second.roots) {
                return first.roots.union(second.roots)
            }
            if let result = first.applying(sign, second) { return result.leaves(type) ? result.roots : nil }
            return nil
        }

        func thrown(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            guard let inner = node["sub_expr"].map(Self.bare), inner.kind == "call_expr", let function = inner["fn"] else { return nil }
            return handed(function, facts)
        }

        func absent(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let open = open(node, facts) { return open }
            guard node.kind == "member_ref_expr", let name = node.reference?.name, ["first", "last"].contains(name), let base = node["base"],
                Rule.Trap.Standard.declares(node.reference?.usr ?? "")
            else { return nil }
            return empty(base, facts)
        }

        static func edge(_ node: Rule.Trap.Node, of base: Rule.Trap.Node) -> Swift.Bool {
            let bare = bare(node)
            guard bare.kind == "member_ref_expr", let name = bare.reference?.name, ["startIndex", "endIndex"].contains(name),
                let owner = bare["base"].map(Self.bare)
            else { return false }
            return owner.reference?.name == Self.bare(base).reference?.name
        }

        static func plain(_ node: Rule.Trap.Node) -> Swift.Bool {
            let bare = bare(node)
            if bare.kind == "declref_expr" || constant(bare) || reports(bare) { return true }
            if bare.kind == "member_ref_expr" { return bare["base"].map(plain) ?? false }
            guard Rule.Trap.Interval.of(type: bare.type) != nil, let callee = callee(bare)?.reference, Rule.Trap.Standard.declares(callee.usr)
            else { return false }
            return arguments(bare).allSatisfy(plain)
        }

        static func names(_ pattern: Rule.Trap.Node) -> Swift.Set<Swift.String> {
            var names: Swift.Set<Swift.String> = pattern.kind == "pattern_named" ? [pattern.name] : []
            for child in pattern.children { names.formUnion(Self.names(child)) }
            return names
        }

        func take(_ pattern: Rule.Trap.Node, from initial: Rule.Trap.Node, _ before: Rule.Trap.Facts, _ facts: inout Rule.Trap.Facts) {
            let names = Self.names(pattern)
            facts.shadow(names)
            if Self.exact(Self.bare(initial)) || carried(initial, before) != nil, let name = names.first {
                if !changing.contains(name) { facts.reaches[name] = reach(initial, before) }
                return
            }
            guard let root = open(initial, before)?.first else { return }
            for name in names where !changing.contains(name) || before.open[name] != nil { facts.open[name] = root }
        }

        static func exact(_ node: Rule.Trap.Node) -> Swift.Bool {
            node.kind == "call_expr" && callee(node)?.reference?.name == "init" && labels(node) == ["exactly"] && node.type.hasSuffix("SgD")
                && Rule.Trap.Interval.of(type: arguments(node)[0].type) != nil
        }

        static func reports(_ node: Rule.Trap.Node) -> Swift.Bool {
            guard let callee = callee(node)?.reference else { return false }
            return Rule.Trap.Standard.declares(callee.usr) && signs[callee.name] != nil
        }

        static var signs: [Swift.String: Swift.String] {
            ["addingReportingOverflow": "+", "subtractingReportingOverflow": "-", "multipliedReportingOverflow": "*"]
        }

        func split(_ pattern: Rule.Trap.Node, _ initial: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let whole = initial.kind == "destructure_tuple_expr" ? initial["sub_expr"] ?? initial : initial
            let elements = pattern.all("elements")
            guard Self.reports(Self.bare(whole)), elements.count == 2, let name = Self.names(elements[1]).first, !changing.contains(name),
                !Rule.Trap.Facts.uses(whole, name)
            else { return }
            facts.made[name] = whole
        }

        func overflowing(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            var bare = Self.bare(node)
            if bare.kind == "tuple_element_expr" {
                guard bare.texts["field #"] == "1", let base = bare["base"] else { return nil }
                bare = Self.bare(base)
            }
            if bare.kind == "declref_expr", let name = bare.reference?.name, let made = facts.made[name] { bare = Self.bare(made) }
            guard Self.reports(bare), let name = Self.callee(bare)?.reference?.name, let sign = Self.signs[name],
                let left = Self.receiver(bare), let right = Self.arguments(bare).first
            else { return nil }
            return overflow(sign, left, right, Rule.Trap.Interval.of(type: left.type), facts)
        }

        func vanishes(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let open = open(node, facts) ?? vanished(node, facts) { return open }
            let bare = Self.bare(node)
            guard Self.exact(bare), let type = Rule.Trap.Interval.of(type: "\(bare.type.dropLast(3))D"),
                let reach = reach(Self.arguments(bare)[0], facts), reach.leaves(type)
            else { return nil }
            return reach.roots
        }

        func match(_ subject: Rule.Trap.Node?, _ labels: [Rule.Trap.Node], _ facts: inout Rule.Trap.Facts) {
            let before = facts
            guard let subject else { return }
            for label in labels { label["pattern"].map { facts.shadow(Self.names($0)) } }
            let own = Self.isSelf(subject) && !making && !changing.contains("self") && limit("self", facts).untouched
            let root = own ? "self" : open(subject, facts)?.first
            test(subject, &facts)
            guard let root else {
                facts.path = nil
                return
            }
            facts.path = before.path?.union([root])
            for label in labels {
                guard let pattern = label["pattern"] else { continue }
                for name in Self.names(pattern) { facts.open[name] = "\(root).\(name)" }
            }
        }

        mutating func attempt(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let before = facts
            if let body = node["body"] { value(body, &facts) }
            var after = before
            after.forget(changed(node))
            for item in node.all("catch_stmts") {
                var inside = after
                inside.path = nil
                let outer = caught
                caught = true
                if let body = item["body"] { value(body, &inside) }
                caught = outer
            }
            let through = node.all("catch_stmts").allSatisfy { $0["body"].map(leaves) ?? false }
            if through { facts.forget(changed(node)) } else { facts.fall(back: before, changed(node)) }
            for key in facts.limits.keys where before.limits[key] != facts.limits[key] { facts.limits[key]?.tested = true }
        }

        mutating func traverse(_ node: Rule.Trap.Node, _ sequence: Rule.Trap.Node, _ facts: Rule.Trap.Facts) {
            let type = sequence.type
            if Self.abstract(type) { return }
            let steps = index.witnesses("makeIterator", on: type) + index.witnesses("next", on: type)
            if let start = sequence.start, let end = sequence.end, !steps.isEmpty {
                return pass(sequence, "the iterator", steps, [], sequence, facts, start, end)
            }
        }
    }
#endif
