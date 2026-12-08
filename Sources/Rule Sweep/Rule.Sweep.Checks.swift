public import JSON
public import Rule

extension Rule.Sweep {
    /// The two checks of one repository at the sweep's head, in the shape `census record` reads from
    /// `allocations-*.jsonl` and `validate-*.jsonl`: the allocation counts of its public calls
    /// (`rule codes allocations --count --json`) and its repository rules (`rule codes ci -- package validate`).
    public enum Checks {}
}

extension Rule.Sweep.Checks {
    /// The line of the check `allocations`: `name`, `sha`, `state` (green, red, excepted, or notrun when the count
    /// could not run), `detail`, and the `lines` the count printed for each call and each declaration not counted.
    ///
    /// - Parameters:
    ///   - status: The count's exit status: 0 green or excepted, 1 red, 2 could not run.
    ///   - output: What it wrote on standard output, one JSON object per line.
    ///   - error: What it wrote on standard error: the compiler's messages, or why it could not run.
    public static func allocations(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String, error: Swift.String) -> JSON {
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
        let state = Swift.String(package["state"])
        guard status <= 1, ["green", "red", "excepted"].contains(state) else {
            let why = first(error).isEmpty ? "rule codes allocations --count ended with \(status)" : first(error)
            return line(name: name, sha: sha, state: "notrun", detail: why, lines: lines)
        }
        let counted = Swift.Int(package["counted"]) ?? 0
        let over = Swift.Int(package["over"]) ?? 0
        let uncounted = Swift.Int(package["not counted"]) ?? 0
        let absent = Swift.Int(package["absent"]) ?? 0
        var detail: Swift.String
        switch (state, absent) {
        case ("excepted", 0): detail = "no public call"
        case ("excepted", _): detail = "no public call on the platform of the count, \(absent) on others"
        case (_, 0): detail = "\(counted) calls counted, \(over) over, \(uncounted) not counted"
        default: detail = "\(counted) calls counted, \(over) over, \(uncounted) not counted, \(absent) not on the platform of the count"
        }
        if state == "red", !first(error).isEmpty { detail += "; \(first(error))" }
        return line(name: name, sha: sha, state: state, detail: detail, lines: lines)
    }

    /// The line of the check `validate`: green when the repository rules passed (exit status 0), red when they found
    /// something (1), notrun otherwise; its detail is the first line the rules printed.
    public static func validate(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String) -> JSON {
        let state =
            switch status {
            case 0: "green"
            case 1: "red"
            default: "notrun"
            }
        let detail = first(output).isEmpty && state == "notrun" ? "rule codes ci -- package validate ended with \(status)" : first(output)
        return .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string(state)), ("detail", .string(detail))])
    }

    /// The line of the hop count: `name`, `sha`, `key`, `state` (green when `rule codes hops --json` printed the count of
    /// the package, notrun otherwise), `detail`, and the `functions`, `switches`, `spawns`, `unknown` and `neither` it
    /// printed.
    ///
    /// - Parameters:
    ///   - key: What the count read, as `rule codes sweep choose --hops` keys it; the state keeps it after a count.
    ///   - status: The count's exit status: 0 when it read the objects, 2 when it could not.
    ///   - output: What it wrote on standard output, one JSON object per package.
    ///   - error: What it wrote on standard error: why it could not run.
    public static func hops(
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

    /// The lines of both checks for a repository the sweep could not check, such as one it could not fetch.
    public static func notrun(name: Swift.String, sha: Swift.String, detail: Swift.String) -> (allocations: JSON, validate: JSON) {
        (
            line(name: name, sha: sha, state: "notrun", detail: detail, lines: []),
            .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string("notrun")), ("detail", .string(detail))])
        )
    }

    static func line(name: Swift.String, sha: Swift.String, state: Swift.String, detail: Swift.String, lines: [JSON]) -> JSON {
        .object([
            ("name", .string(name)), ("sha", .string(sha)), ("state", .string(state)),
            ("detail", .string(Swift.String(detail.prefix(300)))), ("lines", .array(lines)),
        ])
    }

    /// The first line that is not empty, at most 300 characters.
    static func first(_ text: Swift.String) -> Swift.String {
        let line = text.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
        return Swift.String(line.prefix(300))
    }
}
