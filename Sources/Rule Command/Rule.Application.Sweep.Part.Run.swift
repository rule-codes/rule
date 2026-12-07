import File_System
import JSON
import Process
import Rule_Composition
public import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep.Part {
    /// One run of a part: what it read from the work directory, and the results it has given so far.
    struct Run {
        let command: Rule.Application.Sweep.Part
        let work: Swift.String
        let platform: Swift.String
        let started: Swift.ContinuousClock.Instant
        let end: Swift.ContinuousClock.Instant
        let plan: Rule_Model::Rule.Composition.Plan.Part
        let heads: [Swift.String: Swift.String]
        let graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node]
        /// The repositories whose `platforms:` leave this platform out.
        let offplatform: Swift.Set<Swift.String>
        /// What runs `swift` and other tools in the composition, with the part's configuration.
        let tool: Rule.Application.Compose
        var results: [JSON] = []
        var done: Swift.Set<Swift.String> = []
        var removed: Swift.Set<Swift.String> = []
        var untested: Swift.Set<Swift.String> = []

        init(_ command: Rule.Application.Sweep.Part) throws(Rule_Model::Rule.Error) {
            self.command = command
            self.started = .now
            self.end = started.advanced(by: .seconds(command.deadline))
            let work = try Rule.Application.Sweep.Part.absolute(command.work)
            self.work = work
            self.platform = command.platform.isEmpty ? Rule.Application.Compose.platformName : command.platform
            let plan = Rule_Model::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
            guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                throw .configuration("plan.json has no part \(command.part)")
            }
            self.plan = part
            self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            var graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node] = [:]
            for node in try Rule.Application.Sweep.graph("\(work)/graph.json") { graph[node.name] = node }
            self.graph = graph
            let os = platform.hasPrefix("linux") ? "linux" : "apple"
            self.offplatform = Swift.Set(graph.values.filter { !$0.runs(on: os) }.map(\.name))
            self.tool = .init(platform: platform, configuration: command.configuration)
        }

        /// Whether the part's time has run out.
        var late: Swift.Bool { Swift.ContinuousClock.now >= end }

        /// The seconds the part has left, at least 1.
        var remaining: Swift.Int {
            Swift.max(1, Swift.Int((end - .now).components.seconds))
        }

        /// One result, once for each repository the part tests.
        mutating func say(_ name: Swift.String, _ state: Swift.String, _ detail: Swift.String, tests: Swift.Int? = nil, seconds: Swift.Int? = nil) {
            guard !done.contains(name), plan.tested.contains(name) else { return }
            done.insert(name)
            results.append(
                .object([
                    ("name", .string(name)),
                    ("sha", .string(heads[name] ?? "")),
                    ("state", .string(state)),
                    ("detail", .string(detail)),
                    ("part", .string(plan.id)),
                    ("platform", .string(platform)),
                    ("tests", tests.map(JSON.number) ?? .null),
                    ("test_seconds", seconds.map(JSON.number) ?? .null),
                ])
            )
            print("\(state) \(name) \(detail.prefix(200))")
        }

        /// The members of the part that depend on `name`, directly or not.
        func dependents(of name: Swift.String) -> [Swift.String] {
            let members = Swift.Set(plan.members)
            var found: Swift.Set<Swift.String> = []
            var queue = [name]
            while let next = queue.popLast() {
                for member in members where graph[member]?.dependencies.contains(next) == true && !found.contains(member) {
                    found.insert(member)
                    queue.append(member)
                }
            }
            return found.sorted()
        }

        /// The repository leaves the part, with every repository that depends on it.
        mutating func remove(_ name: Swift.String, because reason: Swift.String) {
            removed.insert(name)
            for dependent in dependents(of: name) {
                removed.insert(dependent)
                say(dependent, "notbuilt", "it depends on \(name): \(reason)")
            }
        }

        /// Every repository of the part without a result is not run.
        mutating func notrun(_ reason: Swift.String) {
            for name in plan.tested { say(name, "notrun", reason) }
        }

        /// The whole part: fetch, build, test, and the results written.
        mutating func go() async throws(Rule_Model::Rule.Error) {
            let logs = "\(work)/logs"
            try Rule.Application.Compose.make(logs)
            let version = try await tool.swift(["--version"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/swift.txt")
            let swift = version.text.split(separator: "\n").first { $0.lowercased().contains("swift version") }.map(Swift.String.init) ?? ""
            let toolchain: JSON = .object([("part", .string(plan.id)), ("swift", .string(swift)), ("image", .string(command.image))])
            try Rule.Application.Compose.write(toolchain.serialize() + "\n", at: "\(work)/toolchain-\(plan.id).json")
            let fleet = "\(work)/fleet"
            try Rule.Application.Compose.make(fleet)
            let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
            for failure in failed {
                print("fetch failed: \(failure.name): \(failure.error)")
                say(failure.name, "notrun", "its checkout could not be fetched at the sweep's head")
                remove(failure.name, because: "its checkout could not be fetched")
            }
            // A step that fails leaves the results it gave, and every other repository not run.
            do throws(Rule_Model::Rule.Error) {
                let built = try await build(fleet: fleet, logs: logs)
                var timing: [(Swift.String, JSON)] = [("part", .string(plan.id))]
                timing += [("build_seconds", .number(built.seconds)), ("rounds", .number(built.rounds))]
                if built.complete {
                    let tests = Swift.ContinuousClock.now
                    try await test(fleet: fleet, logs: logs)
                    let seconds = Swift.Int((Swift.ContinuousClock.now - tests).components.seconds)
                    print("tests: \(seconds) s")
                    notrun("the part ended before this repository's tests ran")
                    timing.append(("test_seconds", .number(seconds)))
                    let text = JSON.object(timing).serialize() + "\n"
                    try Rule.Application.Compose.write(text, at: "\(work)/timing.json")
                    try Rule.Application.Compose.write(text, at: "\(work)/timing-\(plan.id).json")
                }
            } catch {
                notrun("the part stopped: \(error)")
                try record()
                throw error
            }
            try record()
        }

        /// Writes the results, and a copy named for the part.
        func record() throws(Rule_Model::Rule.Error) {
            let lines = results.map { $0.serialize() + "\n" }.joined()
            try Rule.Application.Compose.write(lines, at: "\(work)/results.jsonl")
            try Rule.Application.Compose.write(lines, at: "\(work)/results-\(plan.id).jsonl")
        }
    }
}

extension Rule.Application.Sweep.Part {
    /// A directory as an absolute path; it is made when it is not there.
    static func absolute(_ text: Swift.String) throws(Rule_Model::Rule.Error) -> Swift.String {
        try Rule.Application.Compose.make(text)
        let path = try Rule.Application.Compose.path(text)
        do throws(File.System.Canonical.Error) {
            return "\(try File.System.Canonical.resolve(path))"
        } catch {
            throw .filesystem("cannot resolve \(text): \(error)")
        }
    }

    /// A detail with the path before a checkout taken out: `…/fleet/` or `…/packages/` and what comes before it
    /// in its word.
    static func shortened(_ text: Swift.String) -> Swift.String {
        for marker in ["/fleet/", "/packages/"] {
            guard let range = text.firstRange(of: marker) else { continue }
            let start = text[..<range.lowerBound].lastIndex { $0 == " " || $0 == ":" }.map { text.index(after: $0) } ?? text.startIndex
            guard text[start] == "/" else { continue }
            return Swift.String(text[..<start]) + Swift.String(text[range.upperBound...])
        }
        return text
    }
}
