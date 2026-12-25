#if Command
    internal import Git
    package import JSON
    import Product_Macro
    package import Rule

    extension Rule.Composition {
        @Memberwise
        package struct Plan: Swift.Sendable, Swift.Equatable {
            package let parts: [Part]

            package init(nodes: [Node], budget: Swift.Int, most: Swift.Int = .max, tested: Swift.Set<Swift.String>? = nil, prefix: Swift.String) {
                let ordered = nodes.sorted { $0.name < $1.name }
                var by: [Swift.String: Node] = [:]
                for node in ordered { by[node.name] = node }
                var closures: [Swift.String: Swift.Set<Swift.String>] = [:]
                for node in ordered {
                    var seen: Swift.Set<Swift.String> = [node.name]
                    var queue = [node.name]
                    while let next = queue.popLast() {
                        for dependency in by[next]?.dependencies ?? [] where by[dependency] != nil && !seen.contains(dependency) {
                            seen.insert(dependency)
                            queue.append(dependency)
                        }
                    }
                    closures[node.name] = seen
                }
                func weight(_ names: some Swift.Sequence<Swift.String>) -> Swift.Int {
                    names.reduce(0) { $0 + (by[$1]?.files ?? 0) + 5 }
                }
                var parts: [Part] = []
                let grouped = Dictionary(grouping: ordered.filter { tested?.contains($0.name) ?? true }) { Self.group(of: $0.kind) }
                for group in 0..<3 {
                    var rest = (grouped[group] ?? []).map(\.name)
                    while !rest.isEmpty {
                        var seed = rest[0]
                        for name in rest where weight(closures[name] ?? []) > weight(closures[seed] ?? []) { seed = name }
                        rest.removeAll { $0 == seed }
                        var chosen = [seed]
                        var set = closures[seed] ?? []
                        var total = weight(set)
                        let cap = Swift.max(budget, total)
                        while !rest.isEmpty, chosen.count < most {
                            var next = rest[0]
                            var cost = weight((closures[next] ?? []).subtracting(set))
                            for name in rest.dropFirst() {
                                let added = weight((closures[name] ?? []).subtracting(set))
                                if added < cost { (next, cost) = (name, added) }
                            }
                            guard total + cost <= cap else { break }
                            rest.removeAll { $0 == next }
                            chosen.append(next)
                            set.formUnion(closures[next] ?? [])
                            total += cost
                        }
                        parts.append(
                            .init(id: "\(prefix)-\(parts.count + 1)", tested: chosen.sorted(), members: set.sorted(), files: total)
                        )
                    }
                }
                self.parts = parts
            }
        }
    }

    extension Rule.Composition.Plan {
    }

    extension Rule.Composition.Plan {
        package var json: JSON {
            .object([("parts", .array(parts.map(\.json)))])
        }

        package init(json: JSON) {
            self.init(parts: (json["parts"].array ?? []).map(Part.init(json:)))
        }
    }

    extension Rule.Composition.Plan.Node {
        package func runs(on platform: Swift.String) -> Swift.Bool {
            platforms.isEmpty || platforms.contains(platform)
        }

        package var json: JSON {
            .object([
                ("name", .string(name)),
                ("sha", .string(sha?.description ?? "")),
                ("class", .string(kind?.name ?? "")),
                ("platforms", .string(platforms.joined(separator: ","))),
                ("target", .string(target)),
                ("files", .number(files)),
                ("deps", .array(dependencies.map(JSON.string))),
                ("content", .string(content)),
                ("nested", .array(nested.map(JSON.string))),
                ("outside", .array(outside.map(JSON.string))),
            ])
        }

        package init(json: JSON) {
            self.init(
                name: Swift.String(json["name"]),
                kind: Rule.Kind(name: Swift.String(json["class"])),
                files: Swift.Int(json["files"]) ?? 0,
                dependencies: (json["deps"].array ?? []).map { Swift.String($0) },
                sha: Git::Git.Object.ID(rawValue: Swift.String(json["sha"])),
                platforms: Self.platforms(Swift.String(json["platforms"])),
                target: Swift.String(json["target"]),
                content: Swift.String(json["content"]),
                nested: (json["nested"].array ?? []).map { Swift.String($0) },
                outside: (json["outside"].array ?? []).map { Swift.String($0) }
            )
        }

        package static func platforms(_ value: Swift.String) -> [Swift.String] {
            value.split(separator: ",").map { name in
                Swift.String(name.filter { $0 != " " && $0 != "\"" && $0 != "'" })
            }.filter { !$0.isEmpty }
        }
    }

    extension Rule.Composition.Plan.Part {
        package static func first(_ owed: Swift.Set<Swift.String>, in parts: [Self]) -> [Self] {
            guard !owed.isEmpty else { return parts }
            let ordered = parts.map { part in
                var part = part
                part.tested = part.tested.filter(owed.contains) + part.tested.filter { !owed.contains($0) }
                return (part: part, owed: part.tested.count(where: owed.contains))
            }
            return ordered.enumerated()
                .sorted { $0.element.owed != $1.element.owed ? $0.element.owed > $1.element.owed : $0.offset < $1.offset }
                .map(\.element.part)
        }
    }

    extension Rule.Composition.Plan.Part {
        package var json: JSON {
            .object([
                ("id", .string(id)),
                ("tested", .array(tested.map(JSON.string))),
                ("members", .array(members.map(JSON.string))),
                ("files", .number(files)),
            ])
        }

        package init(json: JSON) {
            self.init(
                id: Swift.String(json["id"]),
                tested: (json["tested"].array ?? []).map { Swift.String($0) },
                members: (json["members"].array ?? []).map { Swift.String($0) },
                files: Swift.Int(json["files"]) ?? 0
            )
        }
    }

    extension Rule.Composition.Plan {
        static func group(of kind: Rule.Kind?) -> Swift.Int {
            switch kind {
            case .atom, .extensions: 0
            case .standard: 1
            case .composition, .control, nil: 2
            }
        }
    }
#endif
