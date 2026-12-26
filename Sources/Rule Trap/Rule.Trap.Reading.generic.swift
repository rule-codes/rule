#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        mutating func call(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Rule.Trap.Interval? {
            let callee = Self.callee(node)
            let reference = callee?.reference
            let name = reference?.name ?? ""
            let usr = reference?.usr ?? ""
            let arguments = Self.arguments(node)
            let labels = Self.labels(node)
            if name == "resume", resumes(node, &facts) {
                for argument in arguments { value(argument, &facts) }
                return nil
            }
            var receivers: [Rule.Trap.Node] = []
            var function = node["fn"].map(Self.bare)
            var subject = ""
            while let applied = function, applied.kind == "dot_syntax_call_expr" || applied.kind == "constructor_ref_call_expr" {
                for receiver in Self.arguments(applied) {
                    subject = receiver.type
                    guard receiver.kind != "type_expr" else { continue }
                    value(receiver, &facts)
                    receivers.append(receiver)
                }
                function = applied["fn"].map(Self.bare)
            }
            if let function, function.kind != "declref_expr" { value(function, &facts) }

            var values: [Rule.Trap.Interval?] = []
            if name == "&&" || name == "||", arguments.count == 2 {
                values.append(value(arguments[0], &facts))
                var right = facts
                learn(arguments[0], name == "&&", &right)
                narrow(arguments[0], name == "&&", &right)
                values.append(value(arguments[1], &right))
            } else {
                for argument in arguments {
                    let bare = Self.bare(argument)
                    guard bare.kind == "closure_expr" else {
                        values.append(self.values(argument, &facts))
                        continue
                    }
                    once = name == "withLock" || Rule.Trap.Standard.suspends.contains(name)
                    var inside = facts
                    let given = Rule.Trap.Index.parameters(bare)
                    if ["map", "compactMap", "flatMap", "forEach", "filter", "allSatisfy", "contains", "first"].contains(name), Rule.Trap.Standard.declares(usr),
                        given.count == 1, let range = receivers.first.map(Self.bare), range.kind == "binary_expr"
                    {
                        inside.forget([given[0]], fresh: true)
                        span(range, given[0], &inside)
                        spanned = [given[0]]
                    }
                    if name == "map" || name == "flatMap", Rule.Trap.Standard.declares(usr), given.count == 1, let whole = receivers.first, whole.type.hasSuffix("SgD"),
                        let same = key(whole, facts), !changing.contains(same)
                    {
                        if same != given[0] {
                            inside.forget([given[0]], fresh: true)
                            inside.aliases[given[0]] = same
                        }
                        spanned = [given[0]]
                    }
                    let outer = lent
                    for name in given { lent[name] = nil }
                    if Rule.Trap.Standard.declares(usr) { borrow(bare, name, receivers.first) }
                    defer { lent = outer }
                    if Rule.Trap.Standard.suspends.contains(name), let given = bare["params"]?.all("params").first?.name { inside.fresh.insert(given) }
                    value(argument, &inside)
                    values.append(nil)
                }
            }
            if let usr = reference?.usr, !Rule.Trap.Standard.declares(usr), name == "+" || name == "+=", arguments.count == 2,
                Self.bare(arguments[1]).reference?.name == "one", let raised = key(arguments[0], facts), facts.below[raised]?.isEmpty == false
            {
                if name == "+=" { facts.forget([raised]) }
                return nil
            }
            pass(on: node, node["fn"], arguments, facts)
            let given = arguments.contains { $0.kind != "default_argument_expr" } || !receivers.isEmpty
            if callee?.kind != "declref_expr" && callee?.kind != "other_constructor_ref_expr" || usr.isEmpty {
                for argument in arguments { test(argument, &facts) }
                return Rule.Trap.Interval.of(type: node.type)
            }
            if let declaration = index.declarations[usr] {
                let before = calls.count
                defer {
                    let total = calls.count == before + 1 && calls[before].needs == [] && calls[before].callees.allSatisfy(index.bodied.contains)
                    for part in receivers + arguments.filter({ !total || $0.kind == "inout_expr" }) { test(part, &facts) }
                }
                if declaration.requirement {
                    let witnesses = index.witnesses(declaration.name, on: subject)
                    if let start = node.start, let end = node.end, !witnesses.isEmpty {
                        pass(node, declaration.name, witnesses, arguments, receivers.first, facts, start, end)
                    } else {
                        meet(node, usr, arguments, receivers.first, facts)
                    }
                } else if given, let start = node.start, let end = node.end {
                    pass(node, declaration.name, [usr], arguments, receivers.first, facts, start, end)
                    if node.type != "$sSbD", !node.type.hasSuffix("SgD") { for relation in told(node, true, facts) { facts.take(relation) } }
                }
                let known = interval(node, facts)
                facts.forget((receivers + arguments).filter { $0.kind == "inout_expr" }.reduce(into: []) { $0.formUnion(changed($1)) })
                return known
            }
            if Rule.Trap.Standard.synchronized(usr, name) || Rule.Trap.Standard.syntax(usr, name) || Rule.Trap.Standard.data(usr, name, labels) {
                return Rule.Trap.Interval.of(type: node.type)
            }
            guard Rule.Trap.Standard.declares(usr) else {
                if !node.implicit { add(.unseen, node, "code with no recorded precondition") }
                return Rule.Trap.Interval.of(type: node.type)
            }
            if let last = arguments.last { lend(node, name, last, receivers.first, labels, facts) }
            if Self.requirement(usr), Self.abstract(subject) || arguments.contains(where: { Self.abstract($0.type) }) {
                demand(node, name, usr, arguments, labels, receivers.first, &facts)
                for part in receivers + arguments { test(part, &facts) }
                return Rule.Trap.Interval.of(type: node.type)
            }
            let read = standard(node, name, arguments, labels, values, receivers, &facts)
            if !Rule.Trap.Standard.arithmetic.contains(name) {
                facts.forget((receivers + arguments).filter { $0.kind == "inout_expr" }.reduce(into: []) { $0.formUnion(changed($1)) })
            }
            return read
        }

        private func resumes(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Swift.Bool {
            guard let receiver = Self.receiver(node), Self.bare(receiver).kind == "declref_expr", let name = Self.bare(receiver).reference?.name
            else { return false }
            return facts.fresh.remove(name) != nil
        }

        private mutating func standard(
            _ node: Rule.Trap.Node,
            _ name: Swift.String,
            _ arguments: [Rule.Trap.Node],
            _ labels: [Swift.String],
            _ values: [Rule.Trap.Interval?],
            _ receivers: [Rule.Trap.Node],
            _ facts: inout Rule.Trap.Facts
        ) -> Rule.Trap.Interval? {
            let type = Rule.Trap.Interval.of(type: node.type)
            if let kind = Rule.Trap.Standard.traps[name] {
                if kind == .precondition || kind == .assertion, name == "precondition" || name == "assert", let condition = arguments.first {
                    let body = Self.bare(condition)["single_expr_body"] ?? Self.bare(condition)["body"] ?? condition
                    if !holds(body, facts) { add(kind, node, "the condition may not hold", stated: true, shown: broken(body, facts), needs: steady(relations(body, true, facts), facts)) }
                    let before = facts
                    narrow(body, true, &facts)
                    enter(body, true, from: before, &facts)
                    learn(body, true, &facts)
                } else {
                    add(kind, node, "it is reached", stated: true, shown: facts.path, needs: facts.unless)
                }
                return nil
            }
            if Rule.Trap.Standard.arithmetic.contains(name) {
                let result = arithmetic(node, name, arguments, values, &facts)
                if name.count == 2, let target = arguments.first { kept(node, target, nil, facts) }
                return result
            }
            if name == "..<" || name == "..." {
                if arguments.count == 2, !node.implicit, !ordered(arguments[0], arguments[1], facts) {
                    add(.range, node, "the lower bound may pass the upper", shown: crossed(arguments[0], arguments[1], facts))
                    for argument in arguments { test(argument, &facts) }
                }
                return nil
            }
            if name == "abs", let value = values.first ?? nil, let whole = Rule.Trap.Interval.of(type: arguments[0].type) {
                if value.low <= whole.low, whole.low < 0 { add(.arithmetic, node, "the smallest value has no negation", shown: lowest(arguments[0], whole, facts)) }
                return .init(0, Swift.max(value.high, Rule.Trap.Interval.opposite(value.low)))
            }
            if let read = pointer(node, name, arguments, labels, values, receivers.first, facts) { return read ?? type }
            if name == "init" { return initialize(node, arguments, labels, values, &facts) }
            if name == "insert", labels == ["", "at"], arguments.last.flatMap(Self.literal) == .exactly(0) { return type }
            if labels.contains("at") {
                let position = arguments[labels.firstIndex(of: "at") ?? 0]
                let shown = receivers.first.flatMap { base in writing(base) { $0.missing(base, position, facts) } }
                add(.index, node, "the index may be out of bounds", shown: shown)
                for argument in arguments { test(argument, &facts) }
                return type
            }
            if Rule.Trap.Standard.countTaking.contains(name) {
                if arguments.first?.kind != "default_argument_expr", let first = values.first ?? nil, first.low < 0, !labels.contains("while") {
                    add(.precondition, node, "a count may be negative", shown: negative(arguments[0], facts))
                    test(arguments[0], &facts)
                }
                return type
            }
            if name == "index", labels == ["after"], let collection = receivers.first.flatMap({ searched($0, facts) }),
                let position = arguments.first.flatMap({ key($0, facts) }), facts.isBelow(position, "\(collection).endIndex")
            {
                return type
            }
            if name == "quotientAndRemainder", labels == ["dividingBy"], let dividend = receivers.first {
                if let divisor = values[0], divisor.low > 0 || divisor.high < -1 { return type }
                let shown = overflow("/", dividend, arguments[0], Rule.Trap.Interval.of(type: dividend.type), facts)
                add(.arithmetic, node, "the divisor may be zero", shown: shown)
                for argument in arguments { test(argument, &facts) }
                return type
            }
            if Rule.Trap.Standard.removing.contains(name) {
                let collection = receivers.first.flatMap { key($0, facts) }
                let least = collection.flatMap { facts.ranges["\($0).count"]?.low } ?? 0
                let removed = arguments.first.map { Self.literal($0)?.high ?? Swift.Int128.max } ?? 1
                let affix = collection.flatMap { facts.ranges["\($0).hasSuffix"]?.low ?? facts.ranges["\($0).hasPrefix"]?.low } ?? 0
                if Swift.max(least, affix) < removed {
                    let one = arguments.isEmpty || Self.literal(arguments[0]) != nil
                    let shown = one ? receivers.first.flatMap { base in writing(base) { $0.empty(base, facts) } } : nil
                    add(.precondition, node, "the collection may be too short", shown: shown)
                }
                return type
            }
            if name == "stride" {
                if let last = arguments.last, let step = Self.literal(last), step.low != 0 { return nil }
                let step = arguments.last.flatMap { reach($0, facts) }
                add(.precondition, node, "the step may be zero", shown: step.flatMap { $0.holds(0) ? $0.roots : nil })
                return nil
            }
            if name == "split", let place = labels.firstIndex(of: "maxSplits"), arguments[place].kind != "default_argument_expr" {
                if (values[place]?.low ?? -1) < 0 { add(.precondition, node, "a count may be negative", shown: negative(arguments[place], facts)) }
                return type
            }
            if name == "distance", let base = receivers.first, ["$sSS", "$sSs"].contains(where: { base.type.hasPrefix($0) }) {
                if !arguments.allSatisfy({ Self.edge($0, of: base) }) {
                    add(.index, node, "an index may be out of bounds", shown: arguments.compactMap { open($0, facts) }.first)
                }
                return type
            }
            if name == "extracting" || name == "swapAt", let base = receivers.first, let collection = searched(base, facts), !arguments.isEmpty {
                let slice = Self.bare(base).kind == "subscript_expr" || base.type.hasPrefix("$ss10ArraySliceV")
                let outside = arguments.indices.filter { !within(arguments[$0], values[$0], collection, slice: slice, facts) }
                if let place = outside.first {
                    add(.index, node, "the index may be out of bounds", shown: missing(base, arguments[place], facts))
                    for argument in arguments { test(argument, &facts) }
                }
                return type
            }
            guard Rule.Trap.Standard.total.contains(name) else {
                if !node.implicit { add(.unseen, node, "the standard library records no precondition") }
                return type
            }
            if name == "count", let type { return .init(0, Swift.min(type.high, Rule.Trap.Interval.bound)) }
            if name == "??", let known = interval(node, facts) { return known }
            let bounds = values.compactMap { $0 }
            if name == "&", let type, let mask = bounds.map(\.high).filter({ $0 >= 0 }).min() {
                return .init(0, Swift.min(mask, type.high))
            }
            if name == ">>", let type, bounds.count == 2, bounds[0].low >= 0, bounds[1].low >= 0, bounds[1].low == bounds[1].high,
                bounds[1].low < 64
            {
                return .init(Swift.max(type.low, 0), bounds[0].high >> bounds[1].low)
            }
            if name == "min", bounds.count == 2 {
                return .init(Swift.min(bounds[0].low, bounds[1].low), Swift.min(bounds[0].high, bounds[1].high))
            }
            if name == "max", bounds.count == 2 {
                return .init(Swift.max(bounds[0].low, bounds[1].low), Swift.max(bounds[0].high, bounds[1].high))
            }
            return type
        }

        static func generic(_ type: Swift.String) -> Swift.Bool {
            guard type.hasPrefix("$s") else { return false }
            var name = type.dropFirst(2)
            if name.hasSuffix("D") { name = name.dropLast() }
            return name == "x" || name == "q_" || name.hasPrefix("qd_") || (name.hasPrefix("q") && name.hasSuffix("_"))
        }

        private mutating func initialize(
            _ node: Rule.Trap.Node,
            _ arguments: [Rule.Trap.Node],
            _ labels: [Swift.String],
            _ values: [Rule.Trap.Interval?],
            _ facts: inout Rule.Trap.Facts
        ) -> Rule.Trap.Interval? {
            let type = Rule.Trap.Interval.of(type: node.type)
            let same = labels == [""] && (type.flatMap { type in Rule.Trap.Interval.of(type: arguments[0].type)?.within(type) } ?? false)
            defer { if !same { for argument in arguments { test(argument, &facts) } } }
            if labels.contains("uniqueKeysWithValues") { add(.precondition, node, "two keys may be equal", shown: arguments.first.flatMap { open($0, facts) }) }
            for (place, label) in labels.enumerated()
            where ["count", "capacity", "byteCount"].contains(label) && (values[place]?.low ?? -1) < 0 {
                add(.precondition, node, "the count may be negative", shown: negative(arguments[place], facts))
            }
            if labels == ["ascii"], !Self.constant(arguments[0]) {
                add(.precondition, node, "the character may not be ASCII", shown: open(arguments[0], facts))
            }
            if labels.contains("unsafeUninitializedCapacity") { add(.unseen, node, "memory the closure fills") }
            if node.type == "$sSJD", arguments.first?.type == "$sSSD" { add(.precondition, node, "the string may hold other than one character", shown: open(arguments[0], facts)) }
            guard let type, arguments.count == 1, labels.first == "" else { return type }
            let source = arguments[0].type
            if Self.abstract(source) {
                add(.conversion, node, "the value may not fit", shown: open(arguments[0], facts))
                return type
            }
            if source.hasPrefix("$sS") == false && source.hasPrefix("$ss") == false { return type }
            if ["$sSdD", "$sSfD", "$ss7Float16VD", "$s14CoreFoundation7CGFloatVD"].contains(source) {
                add(.conversion, node, "the number may not fit, or be no number", shown: number(arguments[0], facts))
                return type
            }
            guard Rule.Trap.Interval.of(type: source) != nil else { return type }
            let wide = source == "$ss7UInt128VD" && node.type != source && values[0]?.high == Swift.Int128.max
            guard let value = values[0], value.within(type), !wide else {
                let reach = reach(arguments[0], facts)
                let place = key(arguments[0], facts)
                var needs: Swift.Set<Rule.Trap.Relation> = []
                if let place, !wide {
                    if (values[0]?.low ?? .min) < type.low { needs.insert(.from(place, type.low)) }
                    if (values[0]?.high ?? .max) > type.high { needs.insert(.upTo(place, type.high)) }
                    if needs.allSatisfy(facts.proves) { return values[0]?.clipped(type) ?? type }
                }
                add(
                    .conversion,
                    node,
                    "the value may not fit",
                    shown: reach.flatMap { $0.leaves(type) || wide && $0.high == .max ? $0.roots : nil },
                    needs: place == nil || wide ? nil : steady(needs, facts)
                )
                if let place, !wide { for relation in needs where Swift.Int128(place) == nil { facts.take(relation) } }
                return values[0].map { $0.clipped(type) } ?? type
            }
            return value
        }

        private mutating func arithmetic(
            _ node: Rule.Trap.Node,
            _ name: Swift.String,
            _ arguments: [Rule.Trap.Node],
            _ values: [Rule.Trap.Interval?],
            _ facts: inout Rule.Trap.Facts
        ) -> Rule.Trap.Interval? {
            guard let first = arguments.first else { return nil }
            let operand = first.type
            let whole = Rule.Trap.Interval.of(type: operand)
            let duration = operand.hasPrefix("$ss8DurationV")
            let abstract = Self.generic(operand.hasSuffix("zD") ? "\(operand.dropLast(2))D" : operand)
            guard whole != nil || duration || abstract else { return nil }
            if duration, node.type == "$sSdD" { return nil }
            if arguments.count == 1 {
                guard name == "-" else { return nil }
                if let value = values.first ?? nil, let whole, value.low > whole.low || whole.low == 0 {
                    return .init(Rule.Trap.Interval.opposite(value.high), Rule.Trap.Interval.opposite(value.low))
                }
                add(.arithmetic, node, "the smallest value has no negation", shown: whole.flatMap { lowest(first, $0, facts) })
                return whole
            }
            let compound = name.count == 2
            let sign = Swift.String(name.prefix(1))
            var left = values[0]
            let target = key(first, facts)
            if compound, let target, let known = facts.ranges[target] { left = known }
            let right = values[1]
            var result: Rule.Trap.Interval?
            if whole != nil, let left, let right { result = left.applying(sign, right) }
            if compound { store(first, result.flatMap { known in whole.map { known.clipped($0) } }) }
            if sign == "-", let low = target, let high = key(arguments[1], facts), let whole {
                if facts.isAtMost(high, low), whole.low == 0 { result = .init(0, left?.high ?? whole.high) }
            }
            if compound, sign == "+" || sign == "-", let whole, whole.high > Swift.Int128(Swift.Int32.max), Self.literal(arguments[1]) != nil,
                let counted = Self.bare(first).reference?.usr ?? Self.bare(first)["sub_expr"].map(Self.bare)?.reference?.usr,
                index.counters.contains(counted), sign == "+" || whole.low < 0
            {
                if let target { move(target, sign, arguments[1], &facts) }
                return whole
            }
            if let whole, let inside = result, inside.within(whole) {
                if compound, let target {
                    move(target, sign, arguments[1], &facts)
                    facts.ranges[target] = inside
                }
                return inside
            }
            let shown = compound ? writing(first) { $0.overflow(sign, first, arguments[1], whole, facts) } : overflow(sign, first, arguments[1], whole, facts)
            add(.arithmetic, node, sign == "/" || sign == "%" ? "the divisor may be zero" : "the result may not fit", shown: shown, needs: room(sign, first, arguments[1], whole, facts))
            for key in mentions(first, facts).union(mentions(arguments[1], facts)) { facts.limits[key, default: .init()].step = true }
            if compound, let target { move(target, sign, arguments[1], &facts) }
            return result.flatMap { known in whole.map { known.clipped($0) } } ?? whole
        }

        private func room(
            _ sign: Swift.String,
            _ left: Rule.Trap.Node,
            _ right: Rule.Trap.Node,
            _ type: Rule.Trap.Interval?,
            _ facts: Rule.Trap.Facts
        ) -> Swift.Set<Rule.Trap.Relation>? {
            guard let type, sign == "+" || sign == "-", let step = Self.literal(right)?.low, step >= 0, let place = key(left, facts) else { return nil }
            let edge = sign == "+" ? Rule.Trap.Interval.sum(type.high, -step) : Rule.Trap.Interval.sum(type.low, step)
            return steady([sign == "+" ? .upTo(place, edge) : .from(place, edge)], facts)
        }

        private func move(_ target: Swift.String, _ sign: Swift.String, _ step: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            let one = Self.literal(step) == .exactly(1)
            let falls = sign == "-" && (interval(step, facts)?.low ?? -1) >= 0
            let above = facts.below[target] ?? []
            let most = facts.atMost[target] ?? []
            facts.forget([target])
            if sign == "+", one { for bound in above { facts.set(target, atMost: bound) } }
            if falls { for bound in above.union(most) where bound != target { facts.set(target, atMost: bound) } }
        }
    }
#endif
