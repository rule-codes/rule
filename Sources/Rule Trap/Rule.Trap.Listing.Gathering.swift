#if Command
    import Rule

    extension Rule.Trap.Listing {
        struct Gathering {
            var index = Rule.Trap.Index()
            var bodies: [Rule.Trap.Body] = []
            var owners: [Swift.String: [Swift.Int]] = [:]
        }
    }

    extension Rule.Trap.Listing.Gathering {
        mutating func gather(_ nodes: [Rule.Trap.Node], file: Swift.String, module: Rule.Trap.Module, aliases: [Swift.String] = [], given: [Swift.String] = []) {
            for node in nodes {
                switch node.kind {
                case "struct_decl", "enum_decl", "extension_decl", "class_decl", "protocol":
                    gather(node.all("members"), file: file, module: module)

                case "var_decl", "subscript_decl":
                    gather(node.all("accessors"), file: file, module: module, aliases: node.texts["usr"].map { [$0] } ?? [], given: Self.parameters(node))

                case "func_decl", "constructor_decl", "destructor_decl", "accessor_decl":
                    guard !node.implicit, let body = node["body"] else { continue }
                    read(body, of: node, file: file, module: module, symbols: (node.texts["usr"].map { [$0] } ?? []) + aliases, given: given)

                case "pattern_binding_decl":
                    guard !node.implicit else { continue }
                    read(node, of: node, file: file, module: module, symbols: [])

                case "top_level_code_decl":
                    guard let body = node["body"] else { continue }
                    read(body, of: node, file: file, module: module, symbols: [])

                default:
                    continue
                }
            }
        }

        private static func parameters(_ node: Rule.Trap.Node) -> [Swift.String] {
            (node["params"]?.all("params") ?? []).map(\.name)
        }

        private mutating func read(
            _ body: Rule.Trap.Node,
            of node: Rule.Trap.Node,
            file: Swift.String,
            module: Rule.Trap.Module,
            symbols: [Swift.String],
            given: [Swift.String] = []
        ) {
            var reading = Rule.Trap.Reading(index: index, parameters: .init(Self.parameters(node) + given))
            reading.read(body)
            let found = reading.found
            let calls = reading.calls
            var made = Rule.Trap.Body(
                usr: symbols.first ?? "",
                file: file,
                module: module.name,
                own: module.own,
                start: node.start ?? 0,
                end: node.end ?? 0
            )
            made.found = found
            made.calls = calls
            for symbol in symbols { owners[symbol, default: []].append(bodies.count) }
            bodies.append(made)
        }

        private func trapping() -> [Swift.Bool] {
            var trapping = bodies.map { body in body.found.contains { $0.kind != .unseen && $0.passed } }
            var changed = true
            while changed {
                changed = false
                for (number, body) in bodies.enumerated() where !trapping[number] {
                    let reaches = body.calls.contains { call in
                        call.passed && call.callees.contains { (owners[$0] ?? []).contains { trapping[$0] } }
                    }
                    if reaches {
                        trapping[number] = true
                        changed = true
                    }
                }
            }
            return trapping
        }

        private func digest(_ number: Swift.Int, _ texts: [Swift.String: Rule.Trap.Text], _ seen: inout Swift.Set<Swift.Int>) -> Swift.UInt64 {
            guard seen.insert(number).inserted else { return 0 }
            let body = bodies[number]
            var value = Self.hash(texts[body.file]?.quoted(body.start, body.end) ?? "")
            for call in body.calls {
                for symbol in call.callees {
                    for callee in owners[symbol] ?? [] { value = value &* 1_099_511_628_211 ^ digest(callee, texts, &seen) }
                }
            }
            return value
        }

        static func hash(_ text: Swift.String) -> Swift.UInt64 {
            text.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ Swift.UInt64($1)) &* 1_099_511_628_211 }
        }

        func listing(texts: [Swift.String: Rule.Trap.Text], answers: [Rule.Trap.Answer]) -> Rule.Trap.Listing {
            let trapping = trapping()
            let safe = Swift.Set(answers.filter(\.safe).map(\.key))
            let preconditions = Swift.Set(answers.filter { !$0.safe }.map(\.key))
            var stated = bodies.map { body in
                body.found.contains(where: \.stated)
            }
            var places: [Rule.Trap] = []
            var answered: [Rule.Trap] = []
            var seenPlaces: Swift.Set<Swift.String> = []
            for round in 0..<2 {
                places = []
                answered = []
                seenPlaces = []
                for (number, body) in bodies.enumerated() where body.own {
                    guard let text = texts[body.file] else { continue }
                    let declaration = text.quoted(body.start, body.end)
                    var found = body.found
                    for call in body.calls {
                        let callees = call.callees.flatMap { owners[$0] ?? [] }
                        let needs = callees.contains { bodies[$0].own ? stated[$0] : trapping[$0] }
                        if needs { found.append(call) }
                    }
                    for one in found.sorted(by: { ($0.start, $0.kind.rawValue) < ($1.start, $1.kind.rawValue) }) {
                        let code = text.quoted(one.start, one.end)
                        if code.isEmpty { continue }
                        var beneath: Swift.UInt64 = 0
                        for symbol in one.callees {
                            var seen: Swift.Set<Swift.Int> = []
                            for callee in owners[symbol] ?? [] { beneath ^= digest(callee, texts, &seen) }
                        }
                        let offset = one.start - body.start
                        let key = Swift.String(Self.hash("\(one.kind.rawValue)\u{0}\(code)\u{0}\(offset)\u{0}\(declaration)\u{0}\(beneath)"), radix: 16)
                        guard seenPlaces.insert("\(body.file):\(one.start):\(one.end):\(one.kind.rawValue)").inserted else { continue }
                        let position = text.position(one.start)
                        let reason = one.kind == .call ? "\(one.reason) has a precondition or can trap" : one.reason
                        let place = Rule.Trap(
                            kind: one.kind,
                            file: body.file,
                            line: position.line,
                            column: position.column,
                            code: code,
                            reason: reason,
                            key: key
                        )
                        if safe.contains(key) {
                            answered.append(place)
                        } else {
                            places.append(place)
                        }
                        if round == 0, preconditions.contains(key) { stated[number] = true }
                    }
                }
            }
            let order: (Rule.Trap, Rule.Trap) -> Swift.Bool = { ($0.file, $0.line, $0.column, $0.kind.rawValue) < ($1.file, $1.line, $1.column, $1.kind.rawValue) }
            return .init(places: places.sorted(by: order), answered: answered.sorted(by: order))
        }
    }
#endif
