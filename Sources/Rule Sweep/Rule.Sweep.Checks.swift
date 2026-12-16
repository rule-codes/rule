package import JSON
internal import Rule
internal import Rule_Counted

extension Rule.Sweep {
    package enum Checks {}
}

extension Rule.Sweep.Checks {
    package static func allocations(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String, error: Swift.String) -> JSON {
        var lines: [JSON] = []
        var package: JSON = .null
        for text in output.split(separator: "\n") where text.hasPrefix("{") {
            let line: JSON
            do { line = try JSON.parse(Swift.String(text)) } catch { continue }
            if !Swift.String(line["call"]).isEmpty || !Swift.String(line["declaration"]).isEmpty {
                lines.append(line)
            } else if !Swift.String(line["package"]).isEmpty {
                package = line
            }
        }
        let said = Swift.String(package["state"])
        guard status <= 1 || (status == 2 && said == "notrun"), ["green", "red", "excepted", "empty", "notbuilt", "notrun"].contains(said) else {
            let why = first(error).isEmpty ? "rule codes allocations --count ended with \(status)" : first(error)
            return line(name: name, sha: sha, state: "notrun", detail: why, lines: lines)
        }
        let causes = Causes(lines)
        let counted = Swift.Int(package["counted"]) ?? 0
        let over = Swift.Int(package["over"]) ?? 0
        let absent = Swift.Int(package["absent"]) ?? 0
        let state = said == "red" && over == 0 && causes.hand.isEmpty && causes.failed > 0 ? "notrun" : said
        let summary =
            "\(counted) calls counted, \(over) over, \(causes.hand.count) to count by hand, \(causes.failed) the tool failed on"
            + (absent > 0 ? ", \(absent) not on the platform of the count" : "")
        var detail: Swift.String
        switch (state, absent) {
        case ("empty", 0): detail = "no public call"
        case ("empty", _): detail = "no public call on the platform of the count, \(absent) on others"
        case ("notbuilt", _): detail = first(error)
        case ("notrun", _) where causes.failed > 0: detail = "the tool failed on \(causes.failed) declarations (\(causes.text)); " + summary
        case ("notrun", _): detail = first(error).isEmpty ? summary : first(error)
        case ("red", _) where over == 0 && !causes.hand.isEmpty: detail = summary + "; to count by hand: " + causes.hand.joined(separator: ", ")
        default: detail = summary
        }
        if state == "red", over > 0, !first(error).isEmpty { detail += "; \(first(error))" }
        let counts: [(Swift.String, JSON)] = [("over", .number(over)), ("to count", .number(causes.hand.count)), ("failed", .number(causes.failed))]
        return line(name: name, sha: sha, state: state, detail: detail, lines: lines, counts: counts)
    }

    package static func offplatform(name: Swift.String, sha: Swift.String, platforms: [Swift.String], os: Swift.String) -> JSON? {
        let platform = os == "linux" ? "linux" : "apple"
        guard !platforms.isEmpty, !platforms.contains(platform) else { return nil }
        let detail = "its inventory row names platforms \(platforms.joined(separator: ",")), not \(platform)"
        return line(name: name, sha: sha, state: "offplatform", detail: detail, lines: [])
    }

    package static func validate(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String) -> JSON {
        let state =
            switch status {
            case 0: "green"
            case 1: "red"
            default: "notrun"
            }
        let detail = first(output).isEmpty && state == "notrun" ? "rule codes ci -- package validate ended with \(status)" : first(output)
        return .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string(state)), ("detail", .string(detail))])
    }

    package static func hops(
        name: Swift.String,
        sha: Swift.String,
        key: Swift.String = "",
        status: Swift.Int,
        output: Swift.String,
        error: Swift.String
    ) -> JSON {
        let counts = output.split(separator: "\n").filter { $0.hasPrefix("{") }.compactMap { text -> JSON? in
            do { return try JSON.parse(Swift.String(text)) } catch { return nil }
        }
        let keys = ["functions", "switches", "spawns", "unknown", "neither"]
        guard status == 0,
            let count = counts.first(where: { Swift.String($0["package"]) == name }),
            keys.allSatisfy({ Swift.Int(count[$0]) != nil })
        else {
            let why = first(error).isEmpty ? "rule codes hops --json ended with \(status)" : first(error)
            return .object([("name", .string(name)), ("sha", .string(sha)), ("key", .string(key)), ("state", .string("notrun")), ("detail", .string(why))])
        }
        let functions = Swift.Int(count["functions"]) ?? 0
        let switches = Swift.Int(count["switches"]) ?? 0
        return .object(
            [
                ("name", .string(name)), ("sha", .string(sha)), ("key", .string(key)), ("state", .string("green")),
                ("detail", .string("\(switches) of \(functions) functions can change executor")),
            ] + keys.map { ($0, .number(Swift.Int(count[$0]) ?? 0)) }
        )
    }

    package static func hidden(
        name: Swift.String,
        sha: Swift.String,
        key: Swift.String = "",
        status: Swift.Int,
        output: Swift.String,
        error: Swift.String
    ) -> JSON {
        let objects = output.split(separator: "\n").filter { $0.hasPrefix("{") }.compactMap { text -> JSON? in
            do { return try JSON.parse(Swift.String(text)) } catch { return nil }
        }
        let sources = ["task local", "global", "clock", "random", "environment", "files", "network", "processes"]
        let keys = ["functions", "hidden", "unknown", "clean"] + sources
        guard status == 0,
            let count = objects.first(where: { Swift.String($0["package"]) == name }),
            keys.allSatisfy({ Swift.Int(count[$0]) != nil })
        else {
            let why = first(error).isEmpty ? "rule codes hidden --json ended with \(status)" : first(error)
            return .object([("name", .string(name)), ("sha", .string(sha)), ("key", .string(key)), ("state", .string("notrun")), ("detail", .string(why))])
        }
        let functions = Swift.Int(count["functions"]) ?? 0
        let hidden = Swift.Int(count["hidden"]) ?? 0
        let entries = objects.filter { !Swift.String($0["function"]).isEmpty }
        return .object(
            [
                ("name", .string(name)), ("sha", .string(sha)), ("key", .string(key)), ("state", .string("green")),
                ("detail", .string("\(hidden) of \(functions) functions read state they are not given")),
            ] + keys.map { ($0, .number(Swift.Int(count[$0]) ?? 0)) } + [("entries", .array(entries))]
        )
    }

    package static func readme(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String, error: Swift.String) -> JSON {
        let text = output.split(separator: "\n").last { $0.hasPrefix("{") }.map(Swift.String.init) ?? ""
        let checked: JSON
        do { checked = try JSON.parse(text) } catch { checked = .null }
        let said = Swift.String(checked["state"])
        guard status <= 1, ["green", "red", "not measured"].contains(said) else {
            let why = first(error).isEmpty ? "rule codes readme --check ended with \(status)" : first(error)
            return .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string("notrun")), ("detail", .string(why))])
        }
        let codes = ["README-GENERATED", "README-PROTOCOL-LAW", "README-LAW-BULLET"]
        let measured = Swift.Int(checked["README-PROTOCOL-LAW"]) != nil
        var parts = codes.compactMap { code in Swift.Int(checked[code]).flatMap { $0 > 0 ? "\(code) \($0)" : nil } }
        if !measured { parts.append("protocols not measured: no interface record") }
        let state = said == "not measured" ? "notrun" : said
        return .object(
            [
                ("name", .string(name)), ("sha", .string(sha)), ("state", .string(state)),
                ("detail", .string(parts.isEmpty ? "the README is the generated one" : parts.joined(separator: ", "))),
            ] + codes.map { ($0, Swift.Int(checked[$0]).map { JSON.number($0) } ?? .string("not measured")) }
        )
    }

    package static func notrun(name: Swift.String, sha: Swift.String, detail: Swift.String) -> (allocations: JSON, validate: JSON, readme: JSON) {
        let plain: JSON = .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string("notrun")), ("detail", .string(detail))])
        return (line(name: name, sha: sha, state: "notrun", detail: detail, lines: []), plain, plain)
    }

    static func line(
        name: Swift.String,
        sha: Swift.String,
        state: Swift.String,
        detail: Swift.String,
        lines: [JSON],
        counts: [(Swift.String, JSON)] = []
    ) -> JSON {
        .object(
            [
                ("name", .string(name)), ("sha", .string(sha)), ("state", .string(state)),
                ("detail", .string(Swift.String(detail.prefix(300)))),
            ] + counts + [("lines", .array(lines))]
        )
    }

    static func first(_ text: Swift.String) -> Swift.String {
        let line = text.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
        return Swift.String(line.prefix(300))
    }
}
