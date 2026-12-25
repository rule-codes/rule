#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        mutating func store(_ target: Rule.Trap.Node, _ range: Rule.Trap.Interval?) {
            guard let usr = Self.bare(target).reference?.usr, index.floors.contains(usr) else { return }
            if (range?.low ?? -1) < 0 { broken.insert(usr) }
        }

        mutating func check(_ facts: Rule.Trap.Facts) {
            for cap in capped where !facts.proves(cap.relation) { broken.insert(cap.name) }
        }

        mutating func prepare(_ body: Rule.Trap.Node, usr: Swift.String, _ facts: inout Rule.Trap.Facts) {
            guard !index.floors.isEmpty || !index.caps.isEmpty else { return }
            var own: Swift.Set<Swift.String> = []
            func written(_ target: Rule.Trap.Node, checked: Swift.Bool, inner: Swift.Bool) {
                var next = Self.bare(target)
                var top = true
                while next.kind == "member_ref_expr" || next.kind == "subscript_expr", let base = next["base"] {
                    if let usr = next.reference?.usr {
                        if top, !checked, index.floors.contains(usr) { broken.insert(usr) }
                        if index.caps.contains(where: { $0.low == usr || $0.high == usr }) {
                            if Self.isSelf(base), !inner { own.insert(usr) } else { broken.formUnion(index.caps.filter { $0.low == usr || $0.high == usr }.map(\.name)) }
                        }
                    }
                    top = false
                    next = Self.bare(base)
                }
            }
            func visit(_ node: Rule.Trap.Node, _ inner: Swift.Bool) {
                var inner = inner
                switch node.kind {
                case "closure_expr", "func_decl", "defer_stmt": inner = true

                case "assign_expr":
                    if let target = node["dest"] {
                        if target.kind == "tuple_expr" { target.all("elements").forEach { written($0, checked: false, inner: inner) } }
                        written(target, checked: true, inner: inner)
                    }

                case "binary_expr":
                    if let sign = Self.callee(node)?.reference, sign.name.count == 2, sign.name.hasSuffix("="), Rule.Trap.Standard.declares(sign.usr),
                        Rule.Trap.Standard.arithmetic.contains(sign.name)
                    {
                        let arguments = Self.arguments(node)
                        written(arguments[0], checked: true, inner: inner)
                        visit(arguments[1], inner)
                        return
                    }

                case "inout_expr": node["sub_expr"].map { written($0, checked: false, inner: inner) }

                default:
                    if node.kind.hasPrefix("keypath") || node.kind.hasPrefix("key_path") {
                        for usr in Self.usrs(node) {
                            broken.insert(usr)
                            broken.formUnion(index.caps.filter { $0.low == usr || $0.high == usr }.map(\.name))
                        }
                    }
                }
                for child in node.children { visit(child, inner) }
            }
            visit(body, false)
            let owner = making ? index.owner(of: usr) : nil
            capped = index.caps.filter { own.contains($0.low) || own.contains($0.high) || $0.owner == owner }
            if making, !Self.delegates(body) {
                for cap in capped { if let start = index.starts[cap.low] { facts.ranges["self.\(cap.name.prefix { $0 != " " })"] = start } }
            }
            if making, Self.delegates(body), own.isEmpty { capped = [] }
        }

        private static func delegates(_ node: Rule.Trap.Node) -> Swift.Bool {
            if node.kind == "rebind_self_in_constructor_expr" || node.kind == "assign_expr" && node["dest"].map(isSelf) == true { return true }
            return node.children.contains(where: delegates)
        }

        static func usrs(_ node: Rule.Trap.Node) -> [Swift.String] {
            (node.texts["decl_usr"].map { [$0] } ?? []) + node.children.flatMap(usrs)
        }

        func entry(_ usr: Swift.String, _ arguments: [Rule.Trap.Node], _ receiver: Rule.Trap.Node?, _ facts: Rule.Trap.Facts) -> Rule.Trap.Entry? {
            guard let names = index.closed[usr], names.count == arguments.count else { return nil }
            return entry(names, arguments, receiver, facts)
        }

        func entry(_ names: [Swift.String], _ arguments: [Rule.Trap.Node], _ receiver: Rule.Trap.Node?, _ facts: Rule.Trap.Facts) -> Rule.Trap.Entry {
            var entry = Rule.Trap.Entry()
            var given: [(key: Swift.String, name: Swift.String)] = []
            for (name, argument) in zip(names, arguments) where argument.kind != "default_argument_expr" {
                entry.ranges[name] = interval(argument, facts)
                if let key = key(argument, facts), Swift.Int128(key) == nil { given.append((key, name)) }
            }
            if let receiver, receiver.kind != "type_expr", let key = key(receiver, facts) { given.append((key, "self")) }
            func named(_ key: Swift.String) -> [Swift.String] {
                if Swift.Int128(key) != nil { return [key] }
                return given.compactMap { key == $0.key ? $0.name : key.hasPrefix("\($0.key).") ? "\($0.name)\(key.dropFirst($0.key.count))" : nil }
            }
            for relation in facts.relations(where: { !$0.contains("()") }) {
                switch relation {
                case .below(let low, let high):
                    for low in named(low) { for high in named(high) { entry.relations.insert(.below(low, high)) } }

                case .most(let low, let high):
                    for low in named(low) { for high in named(high) { entry.relations.insert(.most(low, high)) } }

                case .from(let key, let bound): for key in named(key) { entry.relations.insert(.from(key, bound)) }
                case .upTo(let key, let bound): for key in named(key) { entry.relations.insert(.upTo(key, bound)) }
                case .apart: continue
                }
            }
            return entry
        }
    }
#endif
