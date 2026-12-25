#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        mutating func block(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            for element in node.all("elements") {
                let changes = lasting(element)
                value(element, &facts)
                let assigns = element.kind == "assign_expr" || element.kind == "binary_expr" || element.kind == "pattern_binding_decl"
                if !assigns { keep(&facts, across: element, changes) }
                if element.kind == "pattern_binding_decl" { facts.forget(changes) }
                if element.kind == "binary_expr", let last = Self.arguments(element).last { facts.forget(changed(last)) }
            }
        }

        private func lasting(_ node: Rule.Trap.Node) -> Swift.Set<Swift.String> {
            guard node.kind == "guard_stmt" || node.kind == "if_stmt" else { return changed(node) }
            let ways = [node["body"], node["then_stmt"], node["else_stmt"]].compactMap { $0 }.filter { !leaves($0) }
            return (node.all("conditions") + ways).reduce(into: []) { $0.formUnion(changed($1)) }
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
                counters[name] = up ? .init(known.low, Rule.Trap.Interval.sum(known.high, bound)) : .init(Rule.Trap.Interval.sum(known.low, -bound), known.high)
            }
            facts.forget(changes)
            facts.fresh = facts.fresh.filter { !names($0, in: node) }
            for (name, range) in counters { facts.ranges[name] = range }
        }

        private func names(_ name: Swift.String, in node: Rule.Trap.Node) -> Swift.Bool {
            if node.kind == "declref_expr", node.reference?.name == name { return true }
            return node.children.contains { names(name, in: $0) }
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
                let first = facts
                let values = values(initial, &facts)
                let before = facts
                let needed = told(initial, true, facts)
                facts.path = open(initial, facts).flatMap { roots in facts.path.map { $0.union(roots) } }
                test(initial, &facts)
                if let pattern = node["pattern"] { take(pattern, from: initial, carried(initial, before) == nil ? before : first, &facts) }
                guard let pattern = node["pattern"], let name = Self.bound(pattern) else { return }
                let known = bounds(of: initial, facts)
                facts.forget([name], fresh: true)
                take(known, for: name, &facts)
                for relation in needed + (Self.exact(Self.bare(initial)) ? Swift.Array(present(initial, before) ?? []) : []) { facts.take(relation) }
                if !changing.contains(name), carried(initial, before) != nil || Self.exact(Self.bare(initial)), let same = key(initial, before) {
                    facts.aliases[name] = same
                } else if let known = summary(of: initial, before)?.summary.range {
                    facts.ranges[name] = known
                }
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
                if let values, facts.aliases[name] == nil { facts.ranges[name] = values }
                let read = Self.bare(initial)
                if read.kind == "member_ref_expr", let member = read.reference, Rule.Trap.Standard.declares(member.usr), let known = Rule.Trap.Standard.values[member.name] {
                    facts.ranges[name] = known
                }
                return
            }
            value(node, &facts)
            learn(node, true, &facts)
            let before = facts
            narrow(node, true, &facts)
            enter(node, true, from: before, &facts)
        }

        private func untaken(_ conditions: [Rule.Trap.Node], _ facts: inout Rule.Trap.Facts) {
            let before = facts
            if conditions.count == 1, conditions[0].kind != "pattern" {
                learn(conditions[0], false, &facts)
                narrow(conditions[0], false, &facts)
                enter(conditions[0], false, from: before, &facts)
                return
            }
            for condition in conditions {
                if condition.kind == "pattern" { condition["initializer"].map { test($0, &facts) } } else { narrow(condition, nil, &facts) }
            }
            let ways = conditions.lazy.compactMap { condition in
                condition.kind == "pattern" ? condition["initializer"].flatMap { vanishes($0, before) } : reaches(condition, false, before)
            }
            facts.path = before.path.flatMap { path in ways.first.map { path.union($0) } }
        }

        private func found(_ name: Swift.String, in initial: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let bare = Self.bare(initial)
            guard let sign = Self.callee(bare)?.reference?.name, let base = Self.receiver(bare), let collection = searched(base, facts) else { return }
            let end = "\(collection).endIndex"
            if sign == "firstRange" {
                facts.set("\(name).lowerBound", atMost: end)
                facts.set("\(name).lowerBound", atMost: "\(name).upperBound")
                facts.set("\(name).upperBound", atMost: end)
            }
            guard ["firstIndex", "lastIndex"].contains(sign) else { return }
            facts.set(name, below: end)
            let searched = Self.bare(base)
            let whole = searched.kind == "subscript_expr" ? searched["base"].map(Self.bare) ?? searched : searched
            if whole.type.hasPrefix("$sSa") || whole.type.hasPrefix("$ss10ArraySliceV") { facts.ranges[name] = .count }
            if whole.type.hasPrefix("$sSa") {
                facts.set(name, below: "\(collection).count")
            }
            if searched.kind == "subscript_expr", let range = Self.arguments(searched).first.map(Self.bare), range.kind == "postfix_unary_expr",
                let start = Self.arguments(range).first.flatMap({ key($0, facts) })
            {
                facts.set(start, atMost: name)
            }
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
            untaken(conditions, &other)
            if conditions.count == 1, conditions[0].kind != "pattern" {
                taken.unless = steady(relations(conditions[0], false, facts), facts)
            }
            other.unless = steady(avoided(conditions, facts), facts)
            let then = node["then_stmt"]
            let otherwise = node["else_stmt"]
            if let then { value(then, &taken) }
            if let otherwise { value(otherwise, &other) }
            let thenLeaves = then.map(leaves) ?? false
            let elseLeaves = otherwise.map(leaves) ?? false
            if thenLeaves, !elseLeaves {
                other.unless = facts.unless
                facts = other
                if let otherwise { keep(&facts, across: otherwise, changed(otherwise)) }
            } else if elseLeaves, !thenLeaves {
                taken.unless = facts.unless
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
            untaken(conditions, &other)
            other.unless = steady(avoided(conditions, facts), facts)
            if let body = node["body"] { value(body, &other) }
            facts = taken
        }

        private func avoided(_ conditions: [Rule.Trap.Node], _ facts: Rule.Trap.Facts) -> Swift.Set<Rule.Trap.Relation>? {
            var inside = facts
            var all: Swift.Set<Rule.Trap.Relation> = []
            for condition in conditions {
                guard condition.kind == "pattern" else {
                    guard let known = relations(condition, true, inside) else { return nil }
                    all.formUnion(known)
                    continue
                }
                guard let initial = condition["initializer"], let known = present(initial, inside) else { return nil }
                all.formUnion(known)
                if let name = condition["pattern"].flatMap(Self.bound), !changing.contains(name), let same = key(initial, inside) { inside.aliases[name] = same }
            }
            return all
        }

        private mutating func invariants(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> [(name: Swift.String, bound: Swift.String)] {
            let changes = changed(node)
            var kept: [(name: Swift.String, bound: Swift.String)] = []
            for name in changes {
                for bound in bounds(named: name, facts) where !changes.contains(where: { bound == $0 || bound.hasPrefix("\($0).") }) {
                    kept.append((name, bound))
                }
            }
            while !kept.isEmpty {
                var trial = self
                trial.assigned = []
                var inside = facts
                trial.keep(&inside, across: node, changes)
                for fact in kept { inside.set(fact.name, atMost: fact.bound) }
                trial.round(node, &inside)
                let written = Swift.Dictionary(grouping: trial.assigned, by: \.name)
                let count = Self.writes(node)
                let holding = kept.filter { fact in
                    let assigned = written[fact.name] ?? []
                    return assigned.count == count[fact.name] && assigned.allSatisfy { $0.atMost.contains(fact.bound) }
                }
                if holding.count == kept.count { return kept }
                kept = holding
            }
            return []
        }

        private func bounds(named name: Swift.String, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String> {
            (facts.atMost[name] ?? []).union(facts.below[name] ?? []).filter { $0.hasSuffix(".endIndex") }
        }

        private static func writes(_ node: Rule.Trap.Node) -> [Swift.String: Swift.Int] {
            var count: [Swift.String: Swift.Int] = [:]
            func visit(_ node: Rule.Trap.Node) {
                if node.kind == "assign_expr" || node.kind == "inout_expr", let target = node["dest"] ?? node["sub_expr"] {
                    let bare = Self.bare(target)
                    if bare.kind == "declref_expr", let name = bare.reference?.name { count[name, default: 0] += 1 }
                }
                for child in node.children { visit(child) }
            }
            visit(node)
            return count
        }

        mutating func loop(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            depth += 1
            defer { depth -= 1 }
            let kept = invariants(node, facts)
            let lows = changed(node).filter { rises($0, in: node) }.flatMap { name in
                facts.atMost.filter { $0.key.hasSuffix(".startIndex") && $0.value.contains(name) }.map { (low: $0.key, name: name) }
            }
            keep(&facts, across: node, changed(node))
            for fact in kept { facts.set(fact.name, atMost: fact.bound) }
            for fact in lows where facts.untouched(fact.low) { facts.set(fact.low, atMost: fact.name) }
            round(node, &facts)
        }

        private func rises(_ name: Swift.String, in node: Rule.Trap.Node) -> Swift.Bool {
            func written(_ node: Rule.Trap.Node?) -> Swift.Bool { node.flatMap { key($0, .init(), plain: true) } == name }
            func step(_ node: Rule.Trap.Node) -> Swift.Bool {
                let bare = Self.bare(node)
                return Self.callee(bare)?.reference?.name == "index" && Self.labels(bare) == ["after"] && written(Self.arguments(bare).first)
            }
            if node.kind == "call_expr", Self.callee(node)?.reference?.name == "formIndex", Self.labels(node) == ["after"], written(Self.arguments(node)[0]["sub_expr"]) {
                return true
            }
            if node.kind == "assign_expr", written(node["dest"]) { return node["src"].map(step) ?? false }
            if node.kind == "inout_expr", written(node["sub_expr"]) { return false }
            return node.children.allSatisfy { rises(name, in: $0) }
        }

        private mutating func round(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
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
            traverse(node, sequence, facts)
            depth += 1
            defer { depth -= 1 }
            keep(&facts, across: node, changed(node))
            var inside = facts
            let bare = Self.bare(sequence)
            inside.path = open(sequence, facts).flatMap { roots in facts.path.map { $0.union(roots) } }
            inside.shadow(Self.names(pattern))
            if let source = source(sequence, facts), Self.sized(sequence.type), let name = Self.bound(pattern) { inside.open[name] = source.root }
            let sign = Self.callee(bare)?.reference?.name
            if let name = Self.bound(pattern) {
                inside.forget([name], fresh: true)
                if sign == "..<" || sign == "..." {
                    span(bare, name, &inside)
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
                narrow(filter, true, &inside)
                inside.path = nil
            }
            if let body = node["body"] { value(body, &inside) }
        }

        func span(_ range: Rule.Trap.Node, _ name: Swift.String, _ facts: inout Rule.Trap.Facts) {
            let bounds = Self.arguments(range)
            guard bounds.count == 2, let sign = Self.callee(range)?.reference?.name, sign == "..<" || sign == "..." else { return }
            if let low = interval(bounds[0], facts), let high = interval(bounds[1], facts) {
                facts.ranges[name] = .init(low.low, Swift.max(low.low, sign == "..<" ? Rule.Trap.Interval.sum(high.high, -1) : high.high))
            }
            guard let upper = key(bounds[1], facts) else { return }
            if sign == "..<" {
                facts.set(name, below: upper)
            } else {
                facts.set(name, atMost: upper)
                if upper.hasSuffix("-1") { facts.set(name, below: Swift.String(upper.dropLast(2))) }
            }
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
                match(node["subject_expr"], labels, &inside)
                if labels.count == 1, let subject, let match = labels[0]["pattern"]?["match_expr"],
                    let literal = Self.arguments(match).first.flatMap(Self.literal)
                {
                    inside.ranges[subject] = literal
                }
                for label in labels {
                    if let filter = label["guard_expr"] {
                        value(filter, &inside)
                        learn(filter, true, &inside)
                        narrow(filter, labels.count == 1 ? true : nil, &inside)
                        inside.path = nil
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
            narrow(test, true, &taken)
            enter(test, true, from: facts, &taken)
            var untaken = facts
            learn(test, false, &untaken)
            narrow(test, false, &untaken)
            enter(test, false, from: facts, &untaken)
            let first = values(then, &taken)
            let second = values(other, &untaken)
            guard let first, let second else { return nil }
            return first.joined(second)
        }

        mutating func closure(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts, _ parameters: [Swift.String]) {
            var inside = facts
            inside.forget(changing)
            if node.kind == "closure_expr", !once { inside.fresh = [] }
            inside.forget(Swift.Set(parameters).subtracting(spanned), fresh: true)
            spanned = []
            inside.shadow(.init(parameters))
            start(parameters, &inside)
            depth += 1
            defer { depth -= 1 }
            if node.kind != "autoclosure_expr" { inside.path = nil }
            nested += 1
            defer { nested -= 1 }
            once = false
            if let body = node["body"] ?? node["single_expr_body"] ?? (node.kind == "brace_stmt" ? node : nil) { value(body, &inside) }
        }

        mutating func bind(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            for entry in node.all("pattern_entries") {
                guard let pattern = entry["pattern"] else { continue }
                let initial = entry["processed_init"] ?? entry["original_init"]
                let values = initial.flatMap { self.values($0, &facts) }
                guard let name = Self.bound(pattern) else {
                    facts.shadow(Self.names(pattern))
                    if let initial { split(pattern, initial, &facts) }
                    continue
                }
                let known = initial.map { bounds(of: $0, facts) }
                let same = initial.flatMap { index.numeric($0.type) || Self.abstract($0.type) || Rule.Trap.Interval.of(type: $0.type) != nil ? key($0, facts) : nil }
                facts.forget([name], fresh: true)
                facts.shadow([name])
                if let initial, !changing.contains(name), Self.plain(initial), !Rule.Trap.Facts.uses(initial, name) { facts.made[name] = initial }
                if let values { facts.ranges[name] = values }
                guard let initial else { continue }
                if let known { take(known, for: name, &facts) }
                if let same, Swift.Int128(same) == nil, same != name, !same.hasPrefix("\(name)."), !same.contains("+"), !same.contains("-") {
                    facts.set(name, atMost: same)
                    facts.set(same, atMost: name)
                }
                if !changing.contains(name) { found(name, in: initial, &facts) }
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

        private func take(
            _ known: (below: Swift.Set<Swift.String>, atMost: Swift.Set<Swift.String>),
            for name: Swift.String,
            _ facts: inout Rule.Trap.Facts
        ) {
            func apart(_ bound: Swift.String) -> Swift.Bool { bound != name && !bound.hasPrefix("\(name).") && !bound.hasPrefix("\(name)+") }
            for bound in known.below where apart(bound) { facts.set(name, below: bound) }
            for bound in known.atMost where apart(bound) { facts.set(name, atMost: bound) }
        }

        mutating func assign(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            guard let source = node["src"], let target = node["dest"] else { return }
            let untested = facts
            let values = values(source, &facts)
            store(target, values)
            if nested == 0, Self.isSelf(target) || making && index.sole.contains(Self.bare(target).reference?.usr ?? "") { conclude(source, facts, from: untested) }
            let before = found.count
            storing = true
            stored = source
            value(target, &facts)
            storing = false
            stored = nil
            found = Swift.Array(found.prefix(before)) + found.dropFirst(before).filter { $0.kind != .unowned || $0.start != target.start }
            guard let name = key(target, facts) else { return }
            let known = bounds(of: source, facts)
            facts.forget(changed(node))
            take(known, for: name, &facts)
            if Self.bare(target).kind == "declref_expr" { assigned.append((name, known.atMost.union(known.below))) }
            if ["declref_expr", "member_ref_expr"].contains(Self.bare(target).kind), let values { facts.ranges[name] = values }
            kept(node, target, source, facts)
        }
    }
#endif
