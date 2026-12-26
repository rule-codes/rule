#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        static func isSelf(_ node: Rule.Trap.Node) -> Swift.Bool {
            let bare = bare(node)
            return bare.kind == "declref_expr" && bare.reference?.name == "self"
        }

        func limit(_ key: Swift.String, _ facts: Rule.Trap.Facts) -> Rule.Trap.Limit {
            var limit = facts.limits[key] ?? .init()
            var prefix = key[...]
            while let dot = prefix.lastIndex(of: ".") {
                prefix = prefix[..<dot]
                if let outer = facts.limits[Swift.String(prefix)], !outer.untouched { limit.tested = true }
            }
            return limit
        }

        private func settled(_ key: Swift.String) -> Swift.Bool {
            writable == key || !changing.contains { key == $0 || key.hasPrefix("\($0).") || $0.hasPrefix("\(key).") }
        }

        func source(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> (key: Swift.String, root: Swift.String)? {
            let bare = Self.bare(node)
            if bare.kind == "declref_expr", let name = bare.reference?.name, name != "self" {
                guard let root = facts.open[name], settled(name) else { return nil }
                return (name, root)
            }
            guard bare.kind == "member_ref_expr", let base = bare["base"], let reference = bare.reference,
                index.free.contains(reference.usr) || given(reference.usr, on: base)
            else { return nil }
            if Self.isSelf(base) {
                let key = "self.\(reference.name)"
                guard !making || !index.free.contains(reference.usr), settled(key) else { return nil }
                return (key, key)
            }
            guard let outer = source(base, facts) else { return nil }
            return ("\(outer.key).\(reference.name)", "\(outer.root).\(reference.name)")
        }

        private func given(_ usr: Swift.String, on base: Rule.Trap.Node) -> Swift.Bool {
            let declaration = index.declarations[usr]
            guard Self.abstract(base.type) || again && declaration != nil else { return false }
            if let declaration { return declaration.requirement && !declaration.hiddenProtocol }
            return Self.requirement(usr)
        }

        func open(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let source = source(node, facts) {
                let inner = facts.limits.contains { $0.key.hasPrefix("\(source.key).") && !$0.value.untouched }
                return limit(source.key, facts).untouched && !inner ? [source.root] : nil
            }
            let bare = Self.bare(node)
            guard bare.kind == "declref_expr", let name = bare.reference?.name, let made = facts.made[name], limit(name, facts).untouched
            else { return nil }
            return open(made, facts)
        }

        func whole(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            if let open = open(node, facts) { return open }
            let bare = Self.bare(node)
            if let usr = Self.callee(bare)?.reference?.usr, index.wrapping.contains(usr) {
                var roots: Swift.Set<Swift.String> = []
                for argument in Self.arguments(bare) {
                    guard let inner = whole(argument, facts), roots.isDisjoint(with: inner) else { return nil }
                    roots.formUnion(inner)
                }
                return roots
            }
            guard let type = Rule.Trap.Interval.of(type: node.type), let reach = reach(node, facts), reach.covers(type) else { return nil }
            return reach.roots
        }

        func mentions(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String> {
            var keys: Swift.Set<Swift.String> = []
            func visit(_ node: Rule.Trap.Node) {
                if let source = source(node, facts) {
                    keys.insert(source.key)
                    return
                }
                if node.kind == "declref_expr", let name = node.reference?.name {
                    if name == "self" { keys.insert("self") }
                    if let reach = facts.reaches[name], !reach.exact { keys.insert(name) }
                    if let made = facts.made[name] {
                        keys.insert(name)
                        visit(made)
                    }
                }
                for part in node.parts where part.key != "range" { visit(part.node) }
            }
            visit(node)
            return keys
        }

        func test(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            for key in mentions(node, facts) { facts.limits[key, default: .init()].tested = true }
        }

        private func limited(_ reach: Rule.Trap.Reach, _ key: Swift.String, _ facts: Rule.Trap.Facts) -> Rule.Trap.Reach? {
            if reach.exact { return reach }
            let limit = limit(key, facts)
            if limit.tested { return nil }
            var limited = reach
            if limit.low { limited.low = nil }
            if limit.high { limited.high = nil }
            return limited
        }

        func reach(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Rule.Trap.Reach? {
            let bare = Self.bare(node)
            if let literal = Self.literal(bare) { return .init(low: literal.low, high: literal.high, roots: []) }
            let optional = Self.exact(bare) || bare.type.hasSuffix("SgD") && carried(bare, facts) != nil
            let spelled = optional ? Swift.String(bare.type.dropLast(3)) + "D" : bare.type
            guard let type = Rule.Trap.Interval.of(type: spelled) else { return nil }
            if let source = source(bare, facts) {
                let counts = bare.reference?.name == "count" && Rule.Trap.Standard.declares(bare.reference?.usr ?? "")
                if counts { return limited(.init(low: 0, high: Rule.Trap.Reach.many, roots: [source.root]), source.key, facts) }
                return limited(.init(low: type.low, high: type.high, roots: [source.root]), source.key, facts)
            }
            if bare.kind == "declref_expr", let name = bare.reference?.name, let known = facts.reaches[name] {
                return limited(known, name, facts)
            }
            if bare.kind == "declref_expr", let name = bare.reference?.name, let made = facts.made[name] {
                return reach(made, facts).flatMap { limited($0, name, facts) }
            }
            if bare.kind == "member_ref_expr", let reference = bare.reference, let base = bare["base"] {
                guard Rule.Trap.Standard.declares(reference.usr) else { return nil }
                if reference.name == "count", let source = source(base, facts), Self.sized(base.type) {
                    return limited(.init(low: 0, high: Rule.Trap.Reach.many, roots: [source.root]), "\(source.key).count", facts)
                }
                if reference.name == "underestimatedCount", let source = source(base, facts), Self.forwards(base.type) {
                    return limited(.init(low: type.low, high: type.high, roots: [source.root]), "\(source.key).underestimatedCount", facts)
                }
                guard reference.name == "max" || reference.name == "min", base.kind == "type_expr" else { return nil }
                let value = reference.name == "max" ? type.high : type.low
                return .init(low: value, high: value, roots: [])
            }
            if let known = carried(bare, facts), let domain = domain(bare), let roots = open(known.argument, facts) {
                return Rule.Trap.Reach(low: domain.low, high: domain.high, roots: roots).clipped(known.summary.range ?? type).clipped(type)
            }
            if let roots = freed(bare, facts) { return .init(low: type.low, high: type.high, roots: roots) }
            guard let callee = Self.callee(bare)?.reference, Rule.Trap.Standard.declares(callee.usr) else { return nil }
            let arguments = Self.arguments(bare)
            if let scale = Self.scale(bare) { return reach(arguments[0], facts)?.applying("*", .init(low: scale, high: scale, roots: []))?.clipped(type) }
            if callee.name == "init", arguments.count == 1 { return converted(bare, arguments[0], type, facts) }
            if callee.name == "-", arguments.count == 1, let inner = reach(arguments[0], facts) {
                return inner.negated.clipped(type)
            }
            guard arguments.count == 2 else { return nil }
            if let first = reach(arguments[0], facts), let second = reach(arguments[1], facts), first.exact, second.exact, let left = first.low, let right = second.low,
                let value = Rule.Trap.Interval.exactly(left).masked(callee.name, .exactly(right))
            {
                return .init(low: value.low, high: value.high, roots: [])
            }
            if callee.name == "&", let mask = Self.literal(arguments[1])?.low, mask >= 0, let inner = reach(arguments[0], facts),
                let source = Rule.Trap.Interval.of(type: arguments[0].type), inner.covers(source)
            {
                return .init(low: 0, high: mask, roots: inner.roots)
            }
            guard Rule.Trap.Standard.arithmetic.contains(callee.name), let left = reach(arguments[0], facts),
                let right = reach(arguments[1], facts)
            else { return nil }
            return left.applying(callee.name, right)?.clipped(type)
        }

        private func converted(
            _ node: Rule.Trap.Node,
            _ argument: Rule.Trap.Node,
            _ type: Rule.Trap.Interval,
            _ facts: Rule.Trap.Facts
        ) -> Rule.Trap.Reach? {
            guard let source = Rule.Trap.Interval.of(type: argument.type), let inner = reach(argument, facts) else { return nil }
            switch Self.labels(node).first {
            case "", "exactly", "clamping": return inner.clipped(type)

            case "truncatingIfNeeded", "bitPattern":
                let bits = source.width >= type.width
                return inner.covers(source) && bits ? .init(low: type.low, high: type.high, roots: inner.roots) : nil

            default: return nil
            }
        }

        static func sized(_ type: Swift.String) -> Swift.Bool {
            [
                "$sSa", "$sSS", "$sSs", "$sSD", "$sSh", "$ss10ArraySliceV", "$ss15ContiguousArrayV", "$sSR", "$sSr", "$sSW", "$sSw", "$ss4SpanV",
                "$ss7RawSpanV",
            ].contains { type.hasPrefix($0) }
        }
    }
#endif
