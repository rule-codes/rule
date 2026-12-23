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
                values.append(value(arguments[1], &right))
            } else {
                for argument in arguments { values.append(self.values(argument, &facts)) }
            }

            if callee?.kind != "declref_expr" && callee?.kind != "other_constructor_ref_expr" || usr.isEmpty {
                if !node.implicit, !local.contains(name) { add(.unseen, node, "a closure") }
                return Rule.Trap.Interval.of(type: node.type)
            }
            if let declaration = index.declarations[usr] {
                if declaration.requirement {
                    let witnesses = index.witnesses(declaration.name, on: subject)
                    if let start = node.start, let end = node.end, !witnesses.isEmpty {
                        calls.append(.init(kind: .call, start: start, end: end, reason: declaration.name, callees: witnesses))
                    } else {
                        add(.unseen, node, "a protocol requirement")
                    }
                } else if declaration.overridable, !receivers.isEmpty {
                    add(.unseen, node, "a method a subclass can override")
                } else if let start = node.start, let end = node.end {
                    calls.append(.init(kind: .call, start: start, end: end, reason: declaration.name, callees: [usr]))
                }
                return Rule.Trap.Interval.of(type: node.type)
            }
            if Rule.Trap.Standard.synchronized(usr, name) || Rule.Trap.Standard.syntax(usr, name) {
                return Rule.Trap.Interval.of(type: node.type)
            }
            guard Rule.Trap.Standard.declares(usr) else {
                if !node.implicit { add(.unseen, node, "code with no recorded precondition") }
                return Rule.Trap.Interval.of(type: node.type)
            }
            return standard(node, name, arguments, labels, values, receivers, &facts)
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
                    if !holds(body, facts) { add(kind, node, "the condition may not hold") }
                    learn(body, true, &facts)
                } else {
                    add(kind, node, "it is reached")
                }
                return nil
            }
            if Rule.Trap.Standard.arithmetic.contains(name) { return arithmetic(node, name, arguments, values, &facts) }
            if name == "..<" || name == "..." {
                if arguments.count == 2, !node.implicit, !ordered(arguments[0], arguments[1], facts) {
                    add(.range, node, "the lower bound may pass the upper")
                }
                return nil
            }
            if name == "abs", let value = values.first ?? nil, let whole = Rule.Trap.Interval.of(type: arguments[0].type) {
                if value.low <= whole.low, whole.low < 0 { add(.arithmetic, node, "the smallest value has no negation") }
                return .init(0, Swift.max(value.high, -value.low))
            }
            if name == "init" { return initialize(node, arguments, labels, values) }
            if labels.contains("at") {
                add(.index, node, "the index may be out of bounds")
                return type
            }
            if Rule.Trap.Standard.countTaking.contains(name) {
                if arguments.first?.kind != "default_argument_expr", let first = values.first ?? nil, first.low < 0, !labels.contains("while") { add(.precondition, node, "a count may be negative") }
                return type
            }
            if name == "index", labels == ["after"], let collection = receivers.first.flatMap({ key($0, facts) }),
                let position = arguments.first.flatMap({ key($0, facts) }), facts.isBelow(position, "\(collection).endIndex")
            {
                return type
            }
            if Rule.Trap.Standard.removing.contains(name) {
                let collection = receivers.first.flatMap { key($0, facts) }
                let least = collection.flatMap { facts.ranges["\($0).count"]?.low } ?? 0
                let removed = arguments.first.map { Self.literal($0)?.high ?? Swift.Int128.max } ?? 1
                let affix = collection.flatMap { facts.ranges["\($0).hasSuffix"]?.low ?? facts.ranges["\($0).hasPrefix"]?.low } ?? 0
                if Swift.max(least, affix) < removed { add(.precondition, node, "the collection may be too short") }
                return type
            }
            if name == "stride" {
                if let last = arguments.last, let step = Self.literal(last), step.low != 0 { return nil }
                add(.precondition, node, "the step may be zero")
                return nil
            }
            guard Rule.Trap.Standard.total.contains(name) else {
                if !node.implicit { add(.unseen, node, "the standard library records no precondition") }
                return type
            }
            if Rule.Trap.Standard.comparisons.contains(name), let first = arguments.first, Self.generic(first.type) {
                add(.unseen, node, "a protocol requirement")
            }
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
            _ values: [Rule.Trap.Interval?]
        ) -> Rule.Trap.Interval? {
            let type = Rule.Trap.Interval.of(type: node.type)
            if labels.contains("uniqueKeysWithValues") { add(.precondition, node, "two keys may be equal") }
            if labels.contains("count") || labels.contains("capacity") {
                for (label, value) in Swift.zip(labels, values) where (label == "count" || label == "capacity") && (value?.low ?? -1) < 0 {
                    add(.precondition, node, "the count may be negative")
                }
            }
            if labels.contains("unsafeUninitializedCapacity") { add(.unseen, node, "memory the closure fills") }
            if node.type == "$sSJD", arguments.first?.type == "$sSSD" { add(.precondition, node, "the string may hold other than one character") }
            guard let type, arguments.count == 1, labels.first == "" else { return type }
            let source = arguments[0].type
            if source.hasPrefix("$sS") == false && source.hasPrefix("$ss") == false { return type }
            if ["$sSdD", "$sSfD", "$ss7Float16VD", "$s14CoreFoundation7CGFloatVD"].contains(source) {
                add(.conversion, node, "the number may not fit, or be no number")
                return type
            }
            guard Rule.Trap.Interval.of(type: source) != nil else { return type }
            guard let value = values[0], value.within(type) else {
                add(.conversion, node, "the value may not fit")
                return type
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
            if arguments.count == 1 {
                guard name == "-" else { return nil }
                if let value = values.first ?? nil, let whole, value.low > whole.low || whole.low == 0 {
                    return .init(-value.high, -value.low)
                }
                add(.arithmetic, node, "the smallest value has no negation")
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
            if sign == "-", let low = target, let high = key(arguments[1], facts), let whole {
                if facts.isAtMost(high, low), whole.low == 0 { result = .init(0, left?.high ?? whole.high) }
            }
            if compound, sign == "+" || sign == "-", let whole, whole.high > Swift.Int128(Swift.Int32.max), Self.literal(arguments[1]) != nil,
                let counted = Self.bare(first).reference?.usr ?? Self.bare(first)["sub_expr"].map(Self.bare)?.reference?.usr,
                index.counters.contains(counted), sign == "+" || whole.low < 0
            {
                if let target { facts.forget([target]) }
                return whole
            }
            if let whole, let inside = result, inside.within(whole) {
                if compound, let target {
                    facts.forget([target])
                    facts.ranges[target] = inside
                }
                return inside
            }
            add(.arithmetic, node, sign == "/" || sign == "%" ? "the divisor may be zero" : "the result may not fit")
            if compound, let target { facts.forget([target]) }
            return whole
        }
    }
#endif
