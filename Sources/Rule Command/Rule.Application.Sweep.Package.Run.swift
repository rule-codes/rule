import Command
import Console
import File_System
import Git
import JSON
import Process
import Rule_Composition
import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep.Package {
    /// One run of a group.
    struct Run {
        let command: Rule.Application.Sweep.Package
        let work: Swift.String
        let scratch: Swift.String
        let end: Swift.ContinuousClock.Instant
        let plan: Rule_Model::Rule.Composition.Plan.Part
        let heads: [Swift.String: Swift.String]
        let graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node]
        let tool: Rule.Application.Compose
        var results: [JSON] = []
        var mirrors: Swift.String = ""

        init(_ command: Rule.Application.Sweep.Package) throws(Rule_Model::Rule.Error) {
            self.command = command
            self.end = Swift.ContinuousClock.now.advanced(by: .seconds(command.deadline))
            let work = try Rule.Application.Sweep.Part.absolute(command.work)
            self.work = work
            self.scratch = command.scratch.isEmpty ? "\(work)/scratch" : command.scratch
            let plan = Rule_Model::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
            guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                throw .configuration("plan.json has no group \(command.part)")
            }
            self.plan = part
            self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            var graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node] = [:]
            for node in try Rule.Application.Sweep.graph("\(work)/graph.json") { graph[node.name] = node }
            self.graph = graph
            self.tool = .init(platform: command.platform)
        }

        mutating func say(_ name: Swift.String, _ state: Swift.String, _ detail: Swift.String, since started: Swift.ContinuousClock.Instant? = nil) {
            let seconds = started.map { Swift.Int((Swift.ContinuousClock.now - $0).components.seconds) }
            results.append(
                .object([
                    ("name", .string(name)),
                    ("sha", .string(heads[name] ?? "")),
                    ("state", .string(state)),
                    ("detail", .string(detail)),
                    ("part", .string(plan.id)),
                    ("platform", .string(command.platform)),
                    ("tests", .null),
                    ("seconds", seconds.map(JSON.number) ?? .null),
                ])
            )
            print("\(state) \(name) \(detail.prefix(200))")
        }

        mutating func go() async throws(Rule_Model::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let logs = "\(work)/logs"
            let fleet = "\(work)/fleet"
            try Rule.Application.Compose.make(logs)
            try Rule.Application.Compose.make(fleet)
            let version = try await tool.swift(["--version"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/swift.txt")
            let swift = version.text.split(separator: "\n").first { $0.lowercased().contains("swift version") }.map(Swift.String.init) ?? ""
            let toolchain: JSON = .object([("part", .string(plan.id)), ("swift", .string(swift)), ("image", .string(command.image))])
            try Rule.Application.Compose.write(toolchain.serialize() + "\n", at: "\(work)/toolchain-\(plan.id).json")
            let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
            let unfetched = Swift.Dictionary(failed.map { ($0.name, $0.error) }, uniquingKeysWith: { first, _ in first })
            let fetched = plan.members.filter { unfetched[$0] == nil }
            let mirrors: JSON = .object([
                (
                    "object",
                    .array(fetched.map { .object([("original", .string("https://github.com/\(Rule.organization)/\($0)")), ("mirror", .string("\(fleet)/\($0)"))]) })
                ),
                ("version", .number(1)),
            ])
            self.mirrors = mirrors.serialize()
            do throws(Rule_Model::Rule.Error) {
                try await measure(fleet: fleet, logs: logs, unfetched: unfetched)
            } catch {
                for name in plan.tested where !results.contains(where: { Swift.String($0["name"]) == name }) {
                    say(name, "notrun", "the group stopped: \(error)")
                }
                try record(since: started)
                throw error
            }
            try record(since: started)
        }

        /// Measures each package of the group in turn.
        mutating func measure(fleet: Swift.String, logs: Swift.String, unfetched: [Swift.String: Swift.String]) async throws(Rule_Model::Rule.Error) {
            for name in plan.tested {
                let t0 = Swift.ContinuousClock.now
                if t0 >= end {
                    say(name, "notrun", "the part's time ran out before this package")
                    continue
                }
                if let error = unfetched[name] {
                    say(name, "notrun", "its checkout could not be fetched: \(error)")
                    continue
                }
                guard try await measure(name, root: "\(fleet)/\(name)", logs: logs, since: t0) else { continue }
                if command.platform == "windows",
                    File.System.Stat.exists(at: try Rule.Application.Compose.path("\(fleet)/\(name)/Tests/Package.swift"))
                {
                    guard try await measure(name, root: "\(fleet)/\(name)/Tests", logs: logs, since: t0) else { continue }
                }
                say(name, "green", "", since: t0)
            }
        }

        /// Writes the results and the timing, and copies named for the group.
        func record(since started: Swift.ContinuousClock.Instant) throws(Rule_Model::Rule.Error) {
            Rule.Application.Sweep.remove(scratch)
            let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
            let timing = JSON.object([("part", .string(plan.id)), ("seconds", .number(seconds))]).serialize() + "\n"
            try Rule.Application.Compose.write(timing, at: "\(work)/timing.json")
            try Rule.Application.Compose.write(timing, at: "\(work)/timing-\(plan.id).json")
            let lines = results.map { $0.serialize() + "\n" }.joined()
            try Rule.Application.Compose.write(lines, at: "\(work)/results.jsonl")
            try Rule.Application.Compose.write(lines, at: "\(work)/results-\(plan.id).jsonl")
            var counts: [Swift.String: Swift.Int] = [:]
            for result in results { counts[Swift.String(result["state"]), default: 0] += 1 }
            print("results: \(counts.keys.sorted().map { "\($0) \(counts[$0] ?? 0)" }.joined(separator: ", "))")
        }
    }
}
