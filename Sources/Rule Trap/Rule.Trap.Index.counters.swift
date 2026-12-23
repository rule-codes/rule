#if Command
    internal import Rule

    extension Rule.Trap.Index {
        mutating func count(_ trees: [Rule.Trap.Node]) {
            var started: Swift.Set<Swift.String> = []
            var spoiled: Swift.Set<Swift.String> = []
            func property(_ node: Rule.Trap.Node) -> Swift.String? {
                let bare = Rule.Trap.Reading.bare(node)
                guard bare.kind == "member_ref_expr", let usr = bare.reference?.usr, !usr.isEmpty else { return nil }
                return usr
            }
            func visit(_ node: Rule.Trap.Node) {
                switch node.kind {
                case "struct_decl", "class_decl", "enum_decl", "extension_decl":
                    let members = node.all("members")
                    for (number, member) in members.enumerated() where member.kind == "pattern_binding_decl" {
                        for entry in member.all("pattern_entries") {
                            guard let initial = entry["processed_init"] ?? entry["original_init"],
                                Rule.Trap.Reading.literal(initial) != nil, number + 1 < members.count,
                                let usr = members[number + 1].texts["usr"]
                            else { continue }
                            started.insert(usr)
                        }
                    }

                case "assign_expr":
                    if let target = node["dest"], let usr = property(target) {
                        if node["src"].flatMap(Rule.Trap.Reading.literal) != nil { started.insert(usr) } else { spoiled.insert(usr) }
                    }

                case "binary_expr":
                    let arguments = Rule.Trap.Reading.arguments(node)
                    if let sign = Rule.Trap.Reading.callee(node)?.reference?.name, arguments.count == 2,
                        sign == "+=" || sign == "-=", Rule.Trap.Reading.literal(arguments[1]) != nil
                    {
                        return
                    }

                case "inout_expr":
                    if let inner = node["sub_expr"], let usr = property(inner) { spoiled.insert(usr) }

                default:
                    break
                }
                if node.kind == "accessor_decl", node.implicit { return }
                for child in node.children { visit(child) }
            }
            for tree in trees { visit(tree) }
            counters.formUnion(started.subtracting(spoiled))
        }
    }
#endif
