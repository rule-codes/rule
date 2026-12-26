#if Command
    import JSON
    import Rule
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep.Listing {
        static let checks = ["results", "allocations", "validate", "hops", "hidden", "readme", "interface", "coverage", "conformances", "laws"]

        func hold() throws(Rule::Rule.Error) {
            for file in try Rule.Application.Sweep.Graph.entries(of: work).sorted()
            where file.hasSuffix(".jsonl") && Self.checks.contains(where: { file.hasPrefix("\($0)-") }) {
                var lines = ""
                for line in try Rule.Application.Sweep.lines("\(work)/\(file)") {
                    let held = list.held(line)
                    if held != line { print("\(Swift.String(line["name"])): \(Swift.String(held["detail"]))") }
                    lines += held.serialize() + "\n"
                }
                try Rule.Application.Compose.write(lines, at: "\(work)/\(file)")
            }
        }

        func remember(in sweeps: Swift.String, run: Swift.String, started: Swift.String) throws(Rule::Rule.Error) {
            var kept: [Swift.String: [Rule::Rule.Sweep.List.Kept.Line]] = [:]
            for file in try Rule.Application.Sweep.Graph.entries(of: work).sorted() {
                guard let kind = Shard.kind(of: file) else { continue }
                for var line in try Rule::Rule.Sweep.List.Kept(lines: try Rule.Application.Sweep.lines("\(work)/\(file)")).lines {
                    if line.origin.run.isEmpty { line.origin = .init(run: run, at: started) }
                    kept[kind, default: []].append(line)
                }
            }
            let folder = "\(sweeps)/\(Self.folder)"
            try Rule.Application.Compose.make(folder)
            try Rule.Application.Compose.write("*.jsonl merge=union\n", at: "\(folder)/.gitattributes")
            for (kind, new) in kept.sorted(by: { $0.key < $1.key }) {
                let file = "\(folder)/\(kind).jsonl"
                var lines = try Rule::Rule.Sweep.List.Kept(lines: try Rule.Application.Sweep.lines(file))
                lines.keep(new)
                try Rule.Application.Compose.write(lines.text, at: file)
                print("\(Self.folder)/\(kind).jsonl keeps \(new.count) results of this list")
            }
        }

        func name(records folder: Swift.String, of run: Swift.String) throws(Rule::Rule.Error) -> Swift.Int {
            guard let id = run.split(separator: "/").last else { throw .configuration("--run \(run) names no run") }
            var named = 0
            for platform in try Rule.Application.Sweep.Graph.entries(of: folder).sorted() where !platform.hasPrefix(".") {
                for file in try Rule.Application.Sweep.Graph.entries(of: "\(folder)/\(platform)").sorted() where file.hasSuffix("-\(id).json") {
                    let record = "\(folder)/\(platform)/\(file)"
                    let members = (try Rule.Application.Sweep.read(record).object ?? []).filter { $0.key != "list" }.map { ($0.key, $0.value) }
                    try Rule.Application.Compose.write(JSON.object([("list", .string(list.digest))] + members).serialize() + "\n", at: record)
                    named += 1
                }
            }
            return named
        }
    }
#endif
