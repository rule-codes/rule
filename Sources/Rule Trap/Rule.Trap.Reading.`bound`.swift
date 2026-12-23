#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        mutating func block(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            for element in node.all("elements") {
                let changes = changed(element)
                value(element, &facts)
                let assigns = element.kind == "assign_expr" || element.kind == "binary_expr" || element.kind == "pattern_binding_decl"
                if !assigns { keep(&facts, across: element, changes) }
            }
        }

        private func keep(_ facts: inout Rule.Trap.Facts, across node: Rule.Trap.Node, _ changes: Swift.Set<Swift.String>) {
            var counters: [Swift.String: Rule.Trap.Interval] = [:]
            var rising: [Swift.String: Swift.Bool] = [:]
            var other: Swift.Set<Swift.String> = []
            func visit(_ node: Rule.Trap.Node) {
                if node.kind == "binary_expr", let sign = Self.callee(node)?.reference?.name, sign == "+=" || sign == "-=" {
                    let arguments = Self.arguments(node)
                    if arguments.count == 2, let name = key(arguments[0], .init()) {
                        if let step = Self.literal(arguments[1]), step.low >= 0, step.high <= 65536 {
                            let up = sign == "+="
                            if let before = rising[name], before != up { other.insert(name) }
                            rising[name] = up
                        } else {
                            other.insert(name)
                        }
                        return
                    }
                }
                if node.kind == "assign_expr", let target = node["dest"], let name = key(target, .init()) { other.insert(name) }
                if node.kind == "inout_expr", let inner = node["sub_expr"], let name = key(inner, .init()) { other.insert(name) }
                for child in node.children { visit(child) }
            }
            visit(node)
            for (name, up) in rising where !other.contains(name) {
                guard let known = facts.ranges[name] else { continue }
                let bound = Rule.Trap.Interval.bound
                counters[name] = up ? .init(known.low, known.high + bound) : .init(known.low - bound, known.high)
            }
            facts.forget(changes)
            for (name, range) in counters { facts.ranges[name] = range }
        }

        func leaves(_ node: Rule.Trap.Node) -> Swift.Bool {
            if node.kind == "if_stmt" {
                guard let then = node["then_stmt"], let other = node["else_stmt"] else { return false }
                return leaves(then) && leaves(other)
            }
            guard node.kind == "brace_stmt" else {
                return ["return_stmt", "throw_stmt", "break_stmt", "continue_stmt", "fail_stmt"].contains(node.kind) || node.type == "$ss5NeverOD"
            }
            return node.all("elements").last.map(leaves) ?? false
        }

        private mutating func condition(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            if node.kind == "pattern" {
                guard let initial = node["initializer"] else { return }
                let values = values(initial, &facts)
                guard let pattern = node["pattern"], let name = Self.bound(pattern) else { return }
                facts.forget([name])
                if pattern.kind == "pattern_optional_some" {
                    found(name, in: initial, &facts)
                    if let spelled = key(initial, facts) { facts.present.insert(spelled) }
                    let bare = Self.bare(initial)
                    if bare.kind == "member_ref_expr", let member = bare.reference?.name, ["first", "last"].contains(member),
                        let base = bare["base"], let collection = key(base, facts)
                    {
                        raise("\(collection).count", to: 1, &facts)
                    }
                }
                if let values { facts.ranges[name] = values }
                return
            }
            value(node, &facts)
            learn(node, true, &facts)
        }

        private func found(_ name: Swift.String, in initial: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let bare = Self.bare(initial)
            guard let sign = Self.callee(bare)?.reference?.name, ["firstIndex", "lastIndex"].contains(sign) else { return }
            var receiver = bare["fn"]
            while let applied = receiver, Self.arguments(applied).isEmpty { receiver = applied["fn"] }
            guard let base = receiver.flatMap({ Self.arguments($0).first }), let collection = key(base, facts) else { return }
            facts.set(name, below: "\(collection).endIndex")
            facts.set(name, below: "\(collection).count")
        }

        static func bound(_ pattern: Rule.Trap.Node) -> Swift.String? {
            if pattern.kind == "pattern_named" { return pattern.name }
            return pattern["sub_pattern"].flatMap(bound)
        }

        mutating func branch(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let conditions = node.all("conditions")
            var taken = facts
            for element in conditions { condition(element, &taken) }
            var other = facts
            if conditions.count == 1, conditions[0].kind != "pattern" { learn(conditions[0], false, &other) }
            let then = node["then_stmt"]
            let otherwise = node["else_stmt"]
            if let then { value(then, &taken) }
            if let otherwise { value(otherwise, &other) }
            let thenLeaves = then.map(leaves) ?? false
            let elseLeaves = otherwise.map(leaves) ?? false
            if thenLeaves, !elseLeaves {
                facts = other
                if let otherwise { keep(&facts, across: otherwise, changed(otherwise)) }
            } else if elseLeaves, !thenLeaves {
                facts = taken
                if let then { keep(&facts, across: then, changed(then)) }
            } else {
                keep(&facts, across: node, changed(node))
            }
        }

        mutating func guarded(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let conditions = node.all("conditions")
            var taken = facts
            for element in conditions { condition(element, &taken) }
            var other = facts
            if conditions.count == 1, conditions[0].kind != "pattern" { learn(conditions[0], false, &other) }
            if let body = node["body"] { value(body, &other) }
            facts = taken
        }

        mutating func loop(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            keep(&facts, across: node, changed(node))
            var inside = facts
            let conditions = node.all("conditions") + node.all("cond")
            if node.kind == "while_stmt" {
                for element in conditions { condition(element, &inside) }
            }
            if let body = node["body"] { value(body, &inside) }
            if node.kind == "repeat_while_stmt" {
                for element in conditions { value(element, &inside) }
            }
        }

        mutating func iterate(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            guard let sequence = node["parsed_sequence"], let pattern = node["pattern"] else { return }
            value(sequence, &facts)
            keep(&facts, across: node, changed(node))
            var inside = facts
            let bare = Self.bare(sequence)
            let sign = Self.callee(bare)?.reference?.name
            if let name = Self.bound(pattern) {
                inside.forget([name])
                if sign == "..<" || sign == "..." {
                    let bounds = Self.arguments(bare)
                    if bounds.count == 2 {
                        let low = values(bounds[0], &inside)
                        let high = values(bounds[1], &inside)
                        if let low, let high { inside.ranges[name] = .init(low.low, sign == "..<" ? high.high - 1 : high.high) }
                        if let upper = key(bounds[1], inside) {
                            if sign == "..<" {
                                inside.set(name, below: upper)
                            } else {
                                inside.set(name, atMost: upper)
                                if upper.hasSuffix("-1") { inside.set(name, below: Swift.String(upper.dropLast(2))) }
                            }
                        }
                    }
                } else if bare.kind == "member_ref_expr", bare.reference?.name == "indices", let base = bare["base"],
                    let collection = key(base, inside)
                {
                    inside.ranges[name] = .count
                    inside.set(name, below: "\(collection).count")
                    inside.set(name, below: "\(collection).endIndex")
                    raise("\(collection).count", to: 1, &inside)
                } else if let element = Rule.Trap.Interval.of(type: pattern.type) {
                    inside.ranges[name] = element
                }
            } else if pattern.kind == "pattern_tuple", sign == "enumerated", let first = pattern.all("elements").first,
                let name = Self.bound(first["pattern"] ?? first)
            {
                inside.forget([name])
                inside.ranges[name] = .count
                var receiver = bare["fn"]
                while let applied = receiver, Self.arguments(applied).isEmpty { receiver = applied["fn"] }
                if let base = receiver.flatMap({ Self.arguments($0).first }), base.type.hasPrefix("$sSa"),
                    let collection = key(base, inside)
                {
                    inside.set(name, below: "\(collection).count")
                }
            }
            if let filter = node["where"] {
                value(filter, &inside)
                learn(filter, true, &inside)
            }
            if let body = node["body"] { value(body, &inside) }
        }

        mutating func choose(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            var subject: Swift.String?
            if let expression = node["subject_expr"] {
                value(expression, &facts)
                subject = key(expression, facts)
            }
            for item in node.all("cases") {
                var inside = facts
                let labels = item.all("case_label_items")
                if labels.count == 1, let subject, let match = labels[0]["pattern"]?["match_expr"],
                    let literal = Self.arguments(match).first.flatMap(Self.literal)
                {
                    inside.ranges[subject] = literal
                }
                for label in labels {
                    if let filter = label["guard_expr"] {
                        value(filter, &inside)
                        learn(filter, true, &inside)
                    }
                }
                if let body = item["body"] { value(body, &inside) }
            }
            keep(&facts, across: node, changed(node))
        }

        mutating func ternary(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Rule.Trap.Interval? {
            guard let test = node["cond_expr"], let then = node["then_expr"], let other = node["else_expr"] else { return nil }
            value(test, &facts)
            var taken = facts
            learn(test, true, &taken)
            var untaken = facts
            learn(test, false, &untaken)
            let first = values(then, &taken)
            let second = values(other, &untaken)
            guard let first, let second else { return nil }
            return first.joined(second)
        }

        mutating func closure(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) {
            var inside = facts
            inside.forget(changing)
            if let body = node["body"] ?? node["single_expr_body"] ?? (node.kind == "brace_stmt" ? node : nil) { value(body, &inside) }
        }

        mutating func bind(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            for entry in node.all("pattern_entries") {
                guard let pattern = entry["pattern"] else { continue }
                let initial = entry["processed_init"] ?? entry["original_init"]
                let values = initial.flatMap { self.values($0, &facts) }
                guard let name = Self.bound(pattern) else { continue }
                facts.forget([name])
                if let values { facts.ranges[name] = values }
                guard let initial else { continue }
                let bare = Self.bare(initial)
                if Self.callee(bare)?.reference?.name == "%", let values, values.low >= 0, let divisor = Self.arguments(bare).last,
                    let spelled = key(divisor, facts)
                {
                    facts.set(name, below: spelled)
                }
                if bare.kind == "array_expr" {
                    let count = bare.all("elements").count
                    facts.ranges["\(name).count"] = .exactly(Swift.Int128(count))
                }
                if bare.kind == "member_ref_expr", bare.reference?.name == "count", let spelled = key(bare, facts),
                    !changing.contains(name)
                {
                    facts.aliases[name] = spelled
                    facts.ranges[spelled] = facts.ranges[spelled] ?? .count
                }
            }
        }

        mutating func assign(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            guard let source = node["src"], let target = node["dest"] else { return }
            let values = values(source, &facts)
            let before = found.count
            value(target, &facts)
            found = Swift.Array(found.prefix(before)) + found.dropFirst(before).filter { $0.kind != .unowned || $0.start != target.start }
            guard let name = key(target, facts) else { return }
            facts.forget([name])
            if Self.bare(target).kind == "declref_expr", let values { facts.ranges[name] = values }
        }
    }
#endif
