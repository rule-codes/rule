package import JSON
package import Rule
package import Rule_Composition

extension Rule.Sweep {
    package enum Reports {}
}

extension Rule.Sweep.Reports {
    package static func interface(name: Swift.String, sha: Swift.String, status: Swift.Int, error: Swift.String) -> JSON {
        let said = last(error)
        guard status == 0 else {
            let why = said.isEmpty ? "census interface ended with \(status)" : said
            return line(name: name, sha: sha, state: "notrun", detail: why)
        }
        return line(name: name, sha: sha, state: "green", detail: said.isEmpty ? "the interface is read" : said)
    }

    package static func coverage(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String, error: Swift.String) -> JSON {
        guard let package = package(in: output, status: status) else {
            return line(name: name, sha: sha, state: "notrun", detail: why(error, "rule codes coverage --json", status))
        }
        let state = Swift.String(package["state"])
        let functions = Swift.Int(package["functions"]) ?? 0
        let never = Swift.Int(package["never executed"]) ?? 0
        let lines = Swift.Int(package["lines"]) ?? 0
        let executed = Swift.Int(package["lines executed"]) ?? 0
        let detail =
            state == "empty"
            ? "no public function"
            : "\(never) of \(functions) functions never ran; \(executed) of \(lines) lines ran"
        return line(name: name, sha: sha, state: state, detail: detail)
    }

    package static func conformances(name: Swift.String, sha: Swift.String, status: Swift.Int, output: Swift.String, error: Swift.String) -> JSON {
        guard let package = package(in: output, status: status) else {
            return line(name: name, sha: sha, state: "notrun", detail: why(error, "rule codes conformances --json", status))
        }
        let state = Swift.String(package["state"])
        let types = Swift.Int(package["types"]) ?? 0
        let missing = Swift.Int(package["possible and missing"]) ?? 0
        let redundant = Swift.Int(package["declared and inferred"]) ?? 0
        let unknown = Swift.Int(package["unknown"]) ?? 0
        let detail =
            state == "empty"
            ? "no public value type"
            : "\(types) types: \(missing) possible and missing, \(redundant) declared and inferred, \(unknown) not asked"
        return line(name: name, sha: sha, state: state, detail: detail)
    }

    package static func tested(_ names: [Swift.String], in nodes: [Rule.Composition.Plan.Node]) -> Swift.Set<Swift.String> {
        var dependencies: [Swift.String: [Swift.String]] = [:]
        for node in nodes { dependencies[node.name] = node.dependencies }
        var tested: Swift.Set<Swift.String> = []
        var next = names
        while let name = next.popLast() {
            guard tested.insert(name).inserted else { continue }
            next += dependencies[name] ?? []
        }
        return tested
    }

    package static func notrun(name: Swift.String, sha: Swift.String, detail: Swift.String) -> JSON {
        line(name: name, sha: sha, state: "notrun", detail: detail)
    }

    static func package(in output: Swift.String, status: Swift.Int) -> JSON? {
        guard status <= 1 else { return nil }
        for text in output.split(separator: "\n").reversed() where text.hasPrefix("{") {
            let parsed: JSON
            do { parsed = try JSON.parse(Swift.String(text)) } catch { continue }
            guard !Swift.String(parsed["package"]).isEmpty else { continue }
            guard ["green", "red", "excepted", "empty"].contains(Swift.String(parsed["state"])) else { return .none }
            return parsed
        }
        return nil
    }

    static func why(_ error: Swift.String, _ command: Swift.String, _ status: Swift.Int) -> Swift.String {
        let said = Rule.Sweep.Checks.first(error)
        return said.isEmpty ? "\(command) ended with \(status)" : said
    }

    static func line(name: Swift.String, sha: Swift.String, state: Swift.String, detail: Swift.String) -> JSON {
        .object([("name", .string(name)), ("sha", .string(sha)), ("state", .string(state)), ("detail", .string(Swift.String(detail.prefix(300))))])
    }

    static func last(_ text: Swift.String) -> Swift.String {
        let line = text.split(separator: "\n").last { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
        return Swift.String(line.prefix(300))
    }
}
