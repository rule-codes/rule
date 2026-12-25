#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        mutating func demand(
            _ node: Rule.Trap.Node,
            _ name: Swift.String,
            _ usr: Swift.String,
            _ arguments: [Rule.Trap.Node],
            _ labels: [Swift.String],
            _ receiver: Rule.Trap.Node?,
            _ facts: inout Rule.Trap.Facts
        ) {
            guard Rule.Trap.Standard.demands(usr, name, labels) else { return }
            if name == "init", Rule.Trap.Interval.of(type: arguments[0].type) == nil, !Self.abstract(arguments[0].type) { return }
            let on = name != "init" && !node.implicit && handsOn(arguments, receiver, facts)
            let after = labels == ["after"] ? arguments.first.flatMap { key($0, facts) } : nil
            if let receiver, let end = key(receiver, facts).map({ "\($0).endIndex" }), let after, facts.isBelow(after, end) {
                if name == "formIndex" { rise(after, end, &facts) }
                return
            }
            if name == "subscript", let receiver, arguments.count == 1, reached(arguments[0], receiver, facts) { return }
            let shown = on ? again ? opened(arguments.filter { !(reach($0, facts)?.exact ?? Self.constant($0)) }, facts) : [] : strayed(name, arguments, receiver, facts)
            let kind: Rule.Trap.Kind = Rule.Trap.Standard.arithmetic.contains(name) ? .arithmetic : name == "init" ? .conversion : .index
            add(kind, node, "a generic type may not accept the value", shown: shown)
            if !found.isEmpty { found[found.count - 1].carried = on }
        }

        private func rise(_ name: Swift.String, _ end: Swift.String, _ facts: inout Rule.Trap.Facts) {
            let lows = facts.atMost.filter { $0.key.hasSuffix(".startIndex") && $0.value.contains(name) }.keys
            facts.forget([name])
            facts.set(name, atMost: end)
            for low in lows { facts.set(low, atMost: name) }
        }

        func handsOn(_ arguments: [Rule.Trap.Node], _ receiver: Rule.Trap.Node?, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            let written = Rule.Trap.Facts()
            let outer = receiver.flatMap { key($0, written, plain: true) }
            func own(_ node: Rule.Trap.Node, state: Swift.Bool) -> Swift.Bool {
                guard let key = key(node, written, plain: true) else { return false }
                let first = Swift.String(key.prefix { $0 != "." })
                guard first == "self" ? state : parameters.contains(first) else { return false }
                if !state, let outer, key.hasPrefix("\(outer).") { return false }
                return !key.contains("+") && !key.contains("-") && Swift.Int128(key) == nil && facts.untouched(key)
            }
            let given = arguments.filter { $0.kind != "default_argument_expr" && $0.kind != "type_expr" }
            return !given.isEmpty && given.allSatisfy { own($0, state: false) } && (receiver.map { $0.kind == "type_expr" || own($0, state: true) } ?? true)
        }

        private func strayed(
            _ name: Swift.String,
            _ arguments: [Rule.Trap.Node],
            _ receiver: Rule.Trap.Node?,
            _ facts: Rule.Trap.Facts
        ) -> Swift.Set<Swift.String>? {
            if arguments.count == 2, Rule.Trap.Standard.arithmetic.contains(name) {
                let fixed = Self.constant(arguments[1]) || Self.bare(arguments[1]).reference?.name == "one"
                if name.hasPrefix("/") || name.hasPrefix("%") { return fixed ? nil : open(arguments[1], facts) }
                return fixed && !name.hasPrefix("*") ? open(arguments[0], facts) : nil
            }
            if name == "init" { return open(arguments[0], facts) }
            guard let receiver, let place = arguments.first.map(Self.bare), place.kind == "member_ref_expr", let base = place["base"],
                let edge = place.reference?.name, key(base, facts) == key(receiver, facts), key(base, facts) != nil
            else { return arguments.lazy.compactMap { reach($0, facts) == nil ? nil : outside($0, facts) }.first }
            return edge == "startIndex" ? open(receiver, facts) : nil
        }

        private func reached(_ place: Rule.Trap.Node, _ base: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            guard let collection = key(base, facts) else { return false }
            let start = "\(collection).startIndex"
            let end = "\(collection).endIndex"
            let bare = Self.bare(place)
            if let sign = Self.callee(bare)?.reference?.name, sign == "..<" || sign == "..." {
                let bounds = Self.arguments(bare).map { key($0, facts) }
                guard let first = bounds.first ?? nil, let last = bounds.last ?? nil else { return false }
                if bounds.count == 2 { return sign == "..<" && facts.isAtMost(start, first) && facts.isAtMost(first, last) && facts.isAtMost(last, end) }
                return (bare.kind == "postfix_unary_expr" || sign == "..<") && facts.isAtMost(start, first) && facts.isAtMost(first, end)
            }
            guard let spelled = key(bare, facts) else { return false }
            return facts.isAtMost(start, spelled) && facts.isBelow(spelled, end)
        }
    }
#endif
