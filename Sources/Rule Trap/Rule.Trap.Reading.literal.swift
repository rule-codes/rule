#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        @discardableResult
        mutating func value(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Rule.Trap.Interval? {
            switch node.kind {
            case "brace_stmt": block(node, &facts)
            case "if_stmt": branch(node, &facts)
            case "guard_stmt": guarded(node, &facts)
            case "while_stmt", "repeat_while_stmt": loop(node, &facts)
            case "for_each_stmt": iterate(node, &facts)
            case "switch_stmt", "switch_expr": choose(node, &facts)
            case "pattern_binding_decl": bind(node, &facts)
            case "ternary_expr": return ternary(node, &facts)
            case "if_expr": branch(node, &facts)
            case "closure_expr", "autoclosure_expr": closure(node, facts)
            case "integer_literal_expr": return Self.literal(node)
            case "declref_expr", "member_ref_expr": return reference(node, &facts)
            case "binary_expr", "prefix_unary_expr", "postfix_unary_expr", "call_expr": return call(node, &facts)
            case "subscript_expr": element(node, &facts)
            case "force_value_expr": unwrap(node, &facts)

            case "force_try_expr":
                add(.try, node, "an error ends the program", shown: thrown(node, facts))
                return descend(node, &facts)

            case "forced_checked_cast_expr":
                add(.cast, node, "the value may be of another type", shown: facts.path == [] ? node["sub_expr"].flatMap { open($0, facts) } : nil)
                return descend(node, &facts)

            case "assign_expr": assign(node, &facts)
            case "do_catch_stmt": attempt(node, &facts)

            case "var_decl":
                if node.all("attrs").contains(where: { $0.flags.contains("unowned") }) { unowned.insert(node.name) }

            case "try_expr", "optional_try_expr":
                let read = descend(node, &facts)
                test(node, &facts)
                return read

            case "capture_list_expr":
                for entry in node.all("capture_list") {
                    let declared = entry["var"] ?? entry
                    if declared.all("attrs").contains(where: { $0.flags.contains("unowned") }) { unowned.insert(declared.name) }
                }
                return descend(node, &facts)

            case "func_decl":
                if let body = node["body"] {
                    local.insert(node.name)
                    closure(body, facts)
                }

            case "load_expr", "paren_expr", "inout_expr", "coerce_expr", "inject_into_optional", "return_stmt", "erasure_expr":
                return descend(node, &facts)

            default:
                descend(node, &facts)
            }
            return nil
        }

        @discardableResult
        private mutating func descend(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Rule.Trap.Interval? {
            var last: Rule.Trap.Interval?
            for part in node.parts where part.key != "range" {
                last = value(part.node, &facts) ?? last
            }
            return node.parts.filter { $0.key != "range" }.count == 1 ? last : nil
        }

        mutating func values(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Rule.Trap.Interval? {
            let read = value(node, &facts)
            let type = Rule.Trap.Interval.of(type: node.type)
            if let key = key(node, facts), let known = facts.ranges[key] { return known }
            if let read { return read }
            return type
        }

        private mutating func reference(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) -> Rule.Trap.Interval? {
            if let base = node["base"] { value(base, &facts) }
            guard let reference = node.reference else { return nil }
            if node.kind == "declref_expr" { facts.fresh.remove(reference.name) }
            if index.declarations[reference.usr]?.unowned == true || (reference.usr.isEmpty && unowned.contains(reference.name)) {
                add(.unowned, node, "the object may be gone", shown: index.free.contains(reference.usr) ? [] : nil)
            }
            if let declaration = index.declarations[reference.usr] {
                if declaration.requirement {
                    let witnesses = index.witnesses(declaration.name, on: node["base"]?.type ?? "")
                    if let start = node.start, let end = node.end, !witnesses.isEmpty {
                        pass(node, declaration.name, witnesses, [], node["base"], facts, start, end)
                    } else {
                        let generic = Self.abstract(node["base"]?.type ?? "") && !declaration.hiddenProtocol
                        add(.unseen, node, "a protocol requirement", shown: generic ? [] : nil)
                    }
                } else if declaration.overridable {
                    add(.unseen, node, "a property a subclass can override", shown: declaration.opened ? [] : nil)
                } else if let start = node.start, let end = node.end, !node.implicit {
                    pass(node, declaration.name, [reference.usr], [], node["base"], facts, start, end)
                }
            } else if Self.requirement(reference.usr), !node.implicit, let base = node["base"], Self.abstract(base.type) {
                add(.unseen, node, "a protocol requirement", shown: [])
            }
            if let key = key(node, facts), let known = facts.ranges[key] { return known }
            if node.kind == "member_ref_expr", let property = property(node, reference.name, reference.usr) { return property }
            return Rule.Trap.Interval.of(type: node.type)
        }

        func property(_ node: Rule.Trap.Node, _ name: Swift.String, _ usr: Swift.String) -> Rule.Trap.Interval? {
            let type = Rule.Trap.Interval.of(type: node.type)
            guard type != nil else { return nil }
            switch name {
            case "bitWidth": return .init(1, 128)
            case "nonzeroBitCount", "leadingZeroBitCount", "trailingZeroBitCount": return .init(0, 128)
            default: break
            }
            if name == "count", type.map({ $0.high > Swift.Int128(Swift.Int32.max) }) == true { return .count }
            guard Rule.Trap.Standard.declares(usr) else { return nil }
            switch name {
            case "count", "underestimatedCount", "capacity", "size", "startIndex", "endIndex": return .count
            case "stride", "alignment": return .init(1, Rule.Trap.Interval.bound)
            case "max": return type.map { .exactly($0.high) }
            case "min": return type.map { .exactly($0.low) }
            case "zero": return .exactly(0)
            default: return nil
            }
        }

        private mutating func unwrap(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            guard let inner = node["sub_expr"] else { return }
            value(inner, &facts)
            if let key = key(inner, facts), facts.present.contains(key) { return }
            let bare = Self.bare(inner)
            if bare.kind == "member_ref_expr", let name = bare.reference?.name, ["first", "last"].contains(name), let base = bare["base"],
                let collection = key(base, facts), (facts.ranges["\(collection).count"]?.low ?? 0) >= 1
            {
                return
            }
            add(.unwrap, node, "the value may be nil", shown: absent(bare, facts))
            test(inner, &facts)
        }

        private mutating func element(_ node: Rule.Trap.Node, _ facts: inout Rule.Trap.Facts) {
            guard let base = node["base"] else { return }
            value(base, &facts)
            let arguments = Self.arguments(node)
            let labels = Self.labels(node)
            let usr = node.reference?.usr ?? ""
            var values: [Rule.Trap.Interval?] = []
            for argument in arguments { values.append(self.values(argument, &facts)) }
            if let declaration = index.declarations[usr] {
                if declaration.requirement {
                    add(.unseen, node, "a protocol requirement", shown: Self.abstract(base.type) && !declaration.hiddenProtocol ? [] : nil)
                } else if let start = node.start, let end = node.end {
                    pass(node, "subscript", [usr], arguments, base, facts, start, end)
                }
                for argument in arguments { test(argument, &facts) }
                return
            }
            if usr.hasPrefix("s:SD"), !(Self.bare(base).type.isEmpty), node.type.hasSuffix("SgD") || node.type.hasSuffix("SgzD") { return }
            if usr.hasPrefix("s:SD"), labels.contains("default") { return }
            if usr.hasPrefix("s:SP") || usr.hasPrefix("s:Sp") { return }
            if Self.requirement(usr), Self.abstract(base.type) {
                add(.unseen, node, "a protocol requirement", shown: [])
                if !found.isEmpty { found[found.count - 1].filled = true }
                return
            }
            guard Rule.Trap.Standard.declares(usr) else {
                add(.unseen, node, "a subscript with no recorded precondition")
                return
            }
            if arguments.count == 1, let collection = searched(base, facts) {
                let slice = Self.bare(base).kind == "subscript_expr" || base.type.hasPrefix("$ss10ArraySliceV")
                if within(arguments[0], values[0], collection, slice: slice, facts) { return }
            }
            add(.index, node, "the index may be out of bounds", shown: arguments.count == 1 ? missing(base, arguments[0], facts) : nil)
            for argument in arguments { test(argument, &facts) }
        }

        private func within(
            _ argument: Rule.Trap.Node,
            _ values: Rule.Trap.Interval?,
            _ collection: Swift.String,
            slice: Swift.Bool,
            _ facts: Rule.Trap.Facts
        ) -> Swift.Bool {
            let bare = Self.bare(argument)
            let count = "\(collection).count"
            let end = "\(collection).endIndex"
            let least = facts.ranges[count]?.low ?? 0
            if slice {
                guard let spelled = key(bare, facts) else { return partial(bare, end, facts) }
                return facts.isBelow(spelled, end)
            }
            if bare.type.contains("UnboundedRange") { return true }
            if let sign = Self.callee(bare)?.reference?.name, ["..<", "...", "..."].contains(sign) {
                let bounds = Self.arguments(bare)
                if bounds.count == 2 {
                    guard let upper = key(bounds[1], facts) else { return false }
                    let fits = sign == "..<" ? upper == count || upper == end || facts.isAtMost(upper, count) : facts.isBelow(upper, count)
                    return fits && ordered(bounds[0], bounds[1], facts)
                }
                if partial(bare, end, facts) { return true }
                if bounds.count == 1, let bound = key(bounds[0], facts) {
                    let partialFrom = bare.kind == "postfix_unary_expr"
                    if partialFrom || sign == "..<" {
                        if bound == "0" || bound == count || bound == end || facts.isAtMost(bound, count) { return true }
                    }
                    if !partialFrom, sign == "...", facts.isBelow(bound, count) { return true }
                    return (Swift.Int128(bound) ?? .max) <= least && (partialFrom || sign == "..<")
                }
                return false
            }
            guard let spelled = key(bare, facts) else { return false }
            if values == nil, facts.isBelow(spelled, end) { return true }
            if let values, values.low >= 0 {
                if values.high < least { return true }
                if facts.isBelow(spelled, count) || facts.isBelow(spelled, end) { return true }
            }
            if let minus = spelled.lastIndex(of: "-"), let step = Swift.Int128(spelled[spelled.index(after: minus)...]), step >= 0 {
                let base = Swift.String(spelled[..<minus])
                if base == count, step >= 1, least >= step { return true }
                if facts.isBelow(base, count), (facts.ranges[base]?.low ?? -1) >= step { return true }
            }
            return false
        }

        private func partial(_ node: Rule.Trap.Node, _ end: Swift.String, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            guard let sign = Self.callee(node)?.reference?.name, sign == "..<" || sign == "..." else { return false }
            let bounds = Self.arguments(node)
            guard let last = bounds.last else { return false }
            let from = bounds.count == 1 && node.kind == "postfix_unary_expr"
            let closed = sign == "..." && !from
            let spelled = key(last, facts)
            let fits = spelled.map { closed ? facts.isBelow($0, end) : facts.isAtMost($0, end) } ?? false
            guard fits || !closed && after(last, end, facts) else { return false }
            return bounds.count == 1 || ordered(bounds[0], last, facts)
        }

        private func after(_ node: Rule.Trap.Node, _ end: Swift.String, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            let bare = Self.bare(node)
            guard Self.callee(bare)?.reference?.name == "index", Self.labels(bare).first == "after",
                let inner = Self.arguments(bare).first, let spelled = key(inner, facts)
            else { return false }
            return facts.isBelow(spelled, end)
        }

        func ordered(_ low: Rule.Trap.Node, _ high: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Bool {
            let lower = key(low, facts)
            let upper = key(high, facts)
            let lowest = lower.flatMap { facts.ranges[$0] } ?? Self.literal(low) ?? Rule.Trap.Interval.of(type: low.type)
            var highest = upper.flatMap { facts.ranges[$0] } ?? Self.literal(high) ?? Rule.Trap.Interval.of(type: high.type)
            if let upper, upper.hasSuffix(".count"), highest?.low ?? -1 < 0 { highest = .count }
            if Self.bare(high).kind == "member_ref_expr", Self.bare(high).reference?.name == "count" { highest = highest ?? .count }
            if let lowest, let highest, lowest.high <= highest.low { return true }
            if let lower, let upper {
                if facts.isAtMost(lower, upper) { return true }
                if upper.hasPrefix("\(lower)+") { return true }
                if facts.isBelow(lower, upper) { return true }
            }
            return false
        }

        static func literal(_ node: Rule.Trap.Node) -> Rule.Trap.Interval? {
            let node = bare(node)
            guard node.kind == "integer_literal_expr", let text = node.texts["value"], let number = number(text) else { return nil }
            return .exactly(node.flags.contains("negative") ? -number : number)
        }

        static func number(_ text: Swift.String) -> Swift.Int128? {
            let digits = text.filter { $0 != "_" }
            for (prefix, radix) in [("0x", 16), ("0o", 8), ("0b", 2)] where digits.hasPrefix(prefix) {
                return Swift.Int128(digits.dropFirst(2), radix: radix)
            }
            return Swift.Int128(digits)
        }
    }
#endif
