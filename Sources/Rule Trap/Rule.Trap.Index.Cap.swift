#if Command
    internal import Rule

    extension Rule.Trap.Index {
        struct Cap: Hashable {
            let owner: Swift.String
            let name: Swift.String
            let low: Swift.String
            let high: Swift.String
            let relation: Rule.Trap.Relation
        }

        func owner(of usr: Swift.String) -> Swift.String? {
            var end = usr.endIndex
            while end > usr.startIndex {
                let last = usr.index(before: end)
                if usr[last] == "V" || usr[last] == "C", structures.contains(Swift.String(usr[..<end])) { return Swift.String(usr[..<end]) }
                end = last
            }
            return nil
        }

        mutating func suppose(_ trees: [Rule.Trap.Node]) {
            var decoded: Swift.Set<Swift.String> = []
            func types(_ node: Rule.Trap.Node, _ body: (Rule.Trap.Node) -> Void) {
                body(node)
                for child in node.all("items") + node.all("members") { types(child, body) }
            }
            for tree in trees {
                types(tree) { node in
                    if node.conforms.contains("s:Se") { decoded.insert(node.texts["extended_type"] ?? node.texts["usr"] ?? "") }
                }
            }
            for tree in trees {
                var found: [Rule.Trap.Node] = []
                types(tree) { node in if ["struct_decl", "class_decl"].contains(node.kind) { found.append(node) } }
                for node in found { fields(of: node, decoded: decoded) }
            }
        }

        static func spelled(_ node: Rule.Trap.Node) -> Swift.String {
            "\(node.name)(\((node["params"]?.all("params") ?? []).map { "\($0.texts["apiName"] ?? "_"):" }.joined()))"
        }

        private static func custom(_ node: Rule.Trap.Node) -> Swift.Bool {
            node.all("attrs").contains { $0.kind == "custom_attr" }
        }

        private static func sealed(_ node: Rule.Trap.Node) -> Swift.Bool {
            if node.flags.contains("let") { return true }
            guard let setter = node.all("accessors").first(where: { $0.flags.contains("set") }) else { return false }
            return ["internal", "private", "fileprivate"].contains(setter.texts["access"] ?? "")
        }

        private mutating func fields(of node: Rule.Trap.Node, decoded: Swift.Set<Swift.String>) {
            guard let owner = node.texts["usr"] else { return }
            structures.insert(owner)
            let members = node.all("members")
            let fields = members.enumerated().filter { $0.element.kind == "var_decl" && $0.element.texts["readImpl"] == "stored" }
            let single = fields.filter { !$0.element.flags.contains("static") }
            if node.kind == "struct_decl", single.count == 1, let one = single.first?.element, let usr = one.texts["usr"],
                one.texts["readWriteImpl"].map({ $0 == "stored" }) ?? true
            {
                sole.insert(usr)
                if numeric(one.texts["interface_type"] ?? "") { numbers.insert(owner) }
            }
            for (place, member) in fields {
                guard member.flags.contains("let"), place > 0, let usr = member.texts["usr"], let value = Self.initial(members[place - 1]) else { continue }
                constants[usr] = value
            }
            let mangled = "$s\(owner.dropFirst(2))"
            let coded = decoded.contains { $0 == owner || $0.hasPrefix(mangled) }
            guard !Self.custom(node), !coded else { return }
            let given = Swift.Set(members.filter { $0.kind == "constructor_decl" && $0.implicit }.flatMap(Self.parameters))
            var lows: [(name: Swift.String, usr: Swift.String)] = []
            for (place, member) in single {
                guard let usr = member.texts["usr"], Self.sealed(member), !Self.custom(member), !given.contains(member.name),
                    let type = Rule.Trap.Interval.of(type: member.texts["interface_type"] ?? "")
                else { continue }
                let entry = place > 0 ? members[place - 1]["pattern_entries"] : nil
                let started = entry.flatMap { $0["processed_init"] ?? $0["original_init"] } != nil
                let start = place > 0 ? Self.initial(members[place - 1]) : nil
                guard !started || (start?.low ?? -1) >= 0 else { continue }
                if type.low < 0 { floors.insert(usr) }
                if let start { starts[usr] = start }
                lows.append((member.name, usr))
            }
            guard node.kind == "struct_decl" else { return }
            for (_, member) in single {
                guard let usr = member.texts["usr"], Self.sealed(member), !Self.custom(member), !given.contains(member.name),
                    Rule.Trap.Reading.sized(member.texts["interface_type"] ?? "")
                else { continue }
                for low in lows {
                    caps.append(
                        .init(
                            owner: owner,
                            name: "\(low.name) \(owner) \(member.name)",
                            low: low.usr,
                            high: usr,
                            relation: .most("self.\(low.name)", "self.\(member.name).count")
                        )
                    )
                }
            }
        }

        func numeric(_ type: Swift.String) -> Swift.Bool {
            var name = type.dropFirst(2)
            while name.hasSuffix("D") || name.hasSuffix("z") { name = name.dropLast() }
            if name.hasSuffix("Sg") { name = name.dropLast(2) }
            return Rule.Trap.Interval.of(type: "$s\(name)D") != nil || numbers.contains("s:\(name)")
        }

        private static func initial(_ node: Rule.Trap.Node) -> Rule.Trap.Interval? {
            guard node.kind == "pattern_binding_decl", let entry = node["pattern_entries"] else { return nil }
            return (entry["processed_init"] ?? entry["original_init"]).flatMap(Rule.Trap.Reading.literal)
        }

        mutating func close(_ trees: [Rule.Trap.Node]) {
            var spoiled: Swift.Set<Swift.String> = []
            var steps: Swift.Set<Swift.String> = []
            var spellings: [Swift.String: Swift.String] = [:]
            func visit(_ node: Rule.Trap.Node, _ open: Swift.Bool) {
                switch node.kind {
                case "protocol":
                    for member in node.all("members") { requirements.insert(Self.spelled(member)) }

                case "func_decl":
                    let named = ["cdecl", "silgen", "expose", "objc", "dynamic", "custom"]
                    let attached = node.all("attrs").contains { attribute in named.contains { attribute.kind.contains($0) } }
                    let labels = (node["params"]?.all("params") ?? []).map { $0.texts["apiName"] ?? "" }
                    if node.name == "index", labels.contains("after") || labels.contains("before") || labels.contains("offsetBy"), let usr = node.texts["usr"] {
                        steps.insert(usr)
                    }
                    if let usr = node.texts["usr"], ["internal", "private", "fileprivate"].contains(node.texts["access"] ?? ""), !open, !attached {
                        closed[usr] = Self.parameters(node)
                        spellings[usr] = Self.spelled(node)
                    }

                default: break
                }
                if let params = node["params"] { spoiled.formUnion(Rule.Trap.Reading.usrs(params)) }
                let inner = open || node.kind == "class_decl" || node.kind.hasSuffix("_decl") && node.kind != "func_decl" && Self.custom(node)
                for child in node.all("items") + node.all("members") + node.all("accessors") { visit(child, inner) }
            }
            for tree in trees { visit(tree, false) }
            for usr in spoiled { closed[usr] = nil }
            for (usr, name) in spellings {
                let base = Swift.String(name.prefix { $0 != "(" })
                if requirements.contains(name) || Rule.Trap.Standard.requirements.contains(base) || steps.contains(usr) { closed[usr] = nil }
            }
        }

        mutating func drop(_ broken: Swift.Set<Swift.String>) -> Swift.Bool {
            let before = floors.count + caps.count
            floors.subtract(broken)
            caps.removeAll { broken.contains($0.name) }
            return floors.count + caps.count < before
        }
    }
#endif
