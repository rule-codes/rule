#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep.Harness {
        package enum Record {}
    }

    extension Rule.Sweep.Harness.Record {
        package static func json(
            lines: [JSON],
            pushed: [JSON],
            tool: Swift.String,
            started: Swift.String,
            rule: Swift.String,
            run: Swift.String
        ) -> JSON {
            var pushes: [Swift.String: JSON] = [:]
            for line in pushed {
                pushes[Swift.String(line["name"])] = .object([("outcome", line["outcome"]), ("commit", line["commit"]), ("reason", line["reason"])])
            }
            let repositories: [JSON] = lines.map { line in
                guard let push = pushes[Swift.String(line["name"])] else { return line }
                return .object((line.object ?? []).filter { key, _ in key != "push" } + [("push", push)])
            }
            .sorted { Swift.String($0["name"]) < Swift.String($1["name"]) }
            func count(_ test: (JSON) -> Swift.Bool) -> JSON { .number(repositories.filter(test).count) }
            let totals = JSON.object([
                ("repositories", .number(repositories.count)),
                ("kept", count { Swift.String($0["verdict"]) == "kept" }),
                ("pushed", count { Swift.String($0["push"]["outcome"]) == "pushed" }),
                ("left", count { Swift.String($0["push"]["outcome"]) == "left" }),
                ("discarded", count { Swift.String($0["verdict"]) == "discarded" }),
                ("unchanged", count { Swift.String($0["verdict"]) == "unchanged" }),
                ("before", .number(repositories.reduce(0) { $0 + (Swift.Int($1["before"]) ?? 0) })),
                ("after", .number(repositories.reduce(0) { $0 + (Swift.Int($1["after"]) ?? 0) })),
            ])
            return .object([
                ("tool", .string(tool)), ("started", .string(started)), ("rule", .string(rule)), ("run", .string(run)),
                ("totals", totals), ("repositories", .array(repositories)),
            ])
        }

        package static func summary(_ record: JSON) -> Swift.String {
            let totals = record["totals"]
            func number(_ key: Swift.String) -> Swift.Int { Swift.Int(totals[key]) ?? 0 }
            var text = "## harness: \(Swift.String(record["tool"]))\n"
            text += "\(number("repositories")) repositories: \(number("kept")) kept (\(number("pushed")) pushed, \(number("left")) left), "
            text += "\(number("discarded")) discarded, \(number("unchanged")) unchanged; findings \(number("before")) → \(number("after"))\n\n"
            for repository in record["repositories"].array ?? [] where Swift.String(repository["verdict"]) != "unchanged" {
                let before = Swift.Int(repository["before"]) ?? 0
                let after = Swift.Int(repository["after"]) ?? 0
                text += "- \(Swift.String(repository["verdict"])) \(Swift.String(repository["name"])): \(before) → \(after) (\(Swift.String(repository["reason"])))"
                let push = repository["push"]
                if !Swift.String(push["outcome"]).isEmpty { text += "; \(Swift.String(push["outcome"])): \(Swift.String(push["reason"]))" }
                text += "\n"
            }
            return text
        }
    }
#endif
