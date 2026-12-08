import Byte
import File_System
import Git
import JSON
import Process
import Rule
import Rule_Composition
import Rule_Sweep

extension Rule.Application.Sweep.Harness {
    /// One run of the harness for one part: what it read from the work directory, and what it found so far.
    struct Run {
        let command: Rule.Application.Sweep.Harness
        let work: Swift.String
        let fleet: Swift.String
        let logs: Swift.String
        let platform: Swift.String
        let rule: Swift.String
        let plan: Rule::Rule.Composition.Plan.Part
        let heads: [Swift.String: Swift.String]
        let graph: [Rule::Rule.Composition.Plan.Node]
        let tool: Rule.Application.Compose
        /// The lint of each repository before its change, and after it.
        var before: [Swift.String: Rule::Rule.Sweep.Lint] = [:]
        var after: [Swift.String: Rule::Rule.Sweep.Lint] = [:]
        /// What the API digester said of each change it compared.
        var interfaces: [Swift.String: Swift.String] = [:]
        /// The repositories whose change is a patch in `<work>/patches`.
        var changed: Swift.Set<Swift.String> = []
        /// The repositories a retire refused, because others use them.
        var refused: Swift.Set<Swift.String> = []

        init(_ command: Rule.Application.Sweep.Harness) throws(Rule::Rule.Error) {
            self.command = command
            let work = try Rule.Application.Sweep.Part.absolute(command.work)
            self.work = work
            self.fleet = "\(work)/fleet"
            self.logs = "\(work)/harnesslogs"
            self.platform = command.platform.isEmpty ? Rule.Application.Compose.platformName : command.platform
            self.rule = command.rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : command.rule
            let plan = Rule::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
            guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                throw .configuration("plan.json has no part \(command.part)")
            }
            self.plan = part
            self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            self.graph = try Rule.Application.Sweep.graph("\(work)/graph.json")
            self.tool = .init(platform: platform, configuration: command.configuration)
        }
    }
}

extension Rule.Application.Sweep.Harness.Run {
    /// The whole harness of the part: fetch, the uses of old names, each repository changed and linted, the part
    /// built and tested, and one line for each repository.
    mutating func go() async throws(Rule::Rule.Error) {
        for directory in [fleet, logs, "\(work)/patches"] { try Rule.Application.Compose.make(directory) }
        let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
        for failure in failed { print("fetch failed: \(failure.name): \(failure.error)") }
        var uses: [Swift.String] = []
        if command.tool != "fix" {
            uses = try await self.uses()
            if command.tool == "uses" {
                let lines = uses.map { $0.hasPrefix("\(fleet)/") ? Swift.String($0.dropFirst(fleet.count + 1)) : $0 }
                try Rule.Application.Compose.write(lines.map { $0 + "\n" }.joined(), at: "\(work)/uses-\(platform)-\(plan.id).txt")
                return
            }
            uses += try fleetwide()
        }
        try Rule.Application.Compose.write(uses.map { $0 + "\n" }.joined(), at: "\(logs)/uses.txt")
        let fleetwide = !(try fleetwide()).isEmpty
        for name in plan.tested where checkedOut(name) {
            if command.tool == "retire", !fleetwide, graph.contains(where: { $0.dependencies.contains(name) }) {
                refused.insert(name)
                continue
            }
            try await change(name)
        }
        var results = try await part()
        if command.tool != "fix", try await lower(results) {
            print("imports lowered; the part is built again")
            // The first build's logs go, so that the second's are read alone; its build products stay.
            Rule.Application.Sweep.remove("\(work)/logs")
            Rule.Application.Sweep.remove("\(work)/composed/logs")
            results = try await part()
        }
        try record(results)
    }

    /// Whether the repository's checkout is there.
    func checkedOut(_ name: Swift.String) -> Swift.Bool {
        File.System.Stat.exists(at: (try? Rule.Application.Compose.path("\(fleet)/\(name)/.git")) ?? "/")
    }

    /// One build of the part that reports every use of an old name: its members, with the tests of those it tests.
    func uses() async throws(Rule::Rule.Error) -> [Swift.String] {
        var arguments: [Swift.String] = []
        let members = Swift.Set(plan.members)
        for name in plan.members where checkedOut(name) {
            arguments.append("\(fleet)/\(name)")
            if !plan.tested.contains(name) { arguments += ["--without-tests", name] }
        }
        for name in command.untested where members.contains(name) { arguments += ["--without-tests", name] }
        for name in command.untraited where members.contains(name) { arguments += ["--without-traits", name] }
        let into = "\(work)/deprecations"
        let run = try await tool.run(
            [rule, "codes", "compose"] + arguments + ["--deprecations-as-warnings", "--build", "--platform", platform, "--into", into],
            shown: "rule codes compose --deprecations-as-warnings --build",
            in: File.Directory(try Rule.Application.Compose.path(work)),
            log: "\(logs)/deprecations.txt"
        )
        var text = run.text
        do {
            for entry in try Rule.Application.Sweep.Graph.entries(of: "\(into)/logs") {
                text += "\n" + (try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(into)/logs/\(entry)")))
            }
        } catch {}
        Rule.Application.Sweep.remove(into)
        let uses = Rule::Rule.Sweep.Harness.uses(in: text, fleet: fleet)
        print("uses of old names: \(uses.count)")
        return uses
    }

    /// The uses of the whole fleet that runs of the tool uses recorded in `<work>/uses/*.txt`, with paths into
    /// this part's checkouts.
    func fleetwide() throws(Rule::Rule.Error) -> [Swift.String] {
        let directory = "\(work)/uses"
        guard File.System.Stat.exists(at: try Rule.Application.Compose.path(directory)) else { return [] }
        var lines: [Swift.String] = []
        for entry in try Rule.Application.Sweep.Graph.entries(of: directory) where entry.hasSuffix(".txt") {
            let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(directory)/\(entry)"))
            lines += text.split(separator: "\n").map { "\(fleet)/\($0)" }
        }
        return lines
    }

    /// The tool's change to one repository, with its lint before and after, its patch, and its public interface
    /// compared with the head's.
    mutating func change(_ name: Swift.String) async throws(Rule::Rule.Error) {
        let root = "\(fleet)/\(name)"
        let directory = File.Directory(try Rule.Application.Compose.path(root))
        let lint = try await self.lint(name, "before")
        before[name] = lint
        after[name] = lint
        switch command.tool {
        case "fix":
            _ = try await tool.run([rule, "codes", "lint", "--fix"], shown: "rule codes lint --fix", in: directory, log: "\(logs)/\(name).fix.txt")

        case "rename":
            let renamed = try await tool.run(
                [rule, "codes", "rename", "--log", "\(logs)/uses.txt", root],
                shown: "rule codes rename",
                in: directory,
                log: "\(logs)/\(name).rename.txt"
            )
            print("\(name): \(Self.last(renamed.text))")

        default:
            let renamed = try await tool.run(
                [rule, "codes", "rename", "--log", "\(logs)/uses.txt", root],
                shown: "rule codes rename",
                in: directory,
                log: "\(logs)/\(name).rename.txt"
            )
            let retired = try await tool.run(
                [rule, "codes", "retire", "--log", "\(logs)/uses.txt", "--renamed", "\(logs)/\(name).rename.txt", root],
                shown: "rule codes retire",
                in: directory,
                log: "\(logs)/\(name).retire.txt"
            )
            print("\(name): \(Self.last(renamed.text)); \(Self.last(retired.text))")
        }
        guard try stage(name) else {
            print("\(name): unchanged")
            return
        }
        after[name] = try await self.lint(name, "after")
        let staged: [Swift.String]
        do throws(Git.Client.Error) {
            staged = try Git.Client().staged(at: directory.path)
        } catch {
            throw .repository("cannot read the change of \(name): \(error)")
        }
        // A change outside the tests may change what other packages see, which a part's build of the repositories
        // below does not show. Retire is left out: deleting forwarders changes the interface on purpose.
        if command.tool != "retire", staged.contains(where: { !$0.hasPrefix("Tests/") }) {
            let compared = try await tool.swift(
                ["package", "diagnose-api-breaking-changes", heads[name] ?? "HEAD"],
                in: directory,
                log: "\(logs)/\(name).api.txt"
            )
            interfaces[name] = Rule::Rule.Sweep.Harness.interface(exitedCleanly: compared.status == .exited(code: 0), output: compared.text)
            Rule.Application.Sweep.remove("\(root)/.build")
        }
        print("\(name): findings \(before[name]?.total ?? 0) -> \(after[name]?.total ?? 0)")
    }

    /// Stages every change of the checkout and writes it as `<work>/patches/<name>.patch`; whether there is one.
    mutating func stage(_ name: Swift.String) throws(Rule::Rule.Error) -> Swift.Bool {
        let path = try Rule.Application.Compose.path("\(fleet)/\(name)")
        let patch: [Swift.UInt8]
        do throws(Git.Client.Error) {
            let client = Git.Client()
            try client.add(at: path)
            patch = try client.patch(at: path)
        } catch {
            throw .repository("cannot stage the change of \(name): \(error)")
        }
        guard !patch.isEmpty else { return false }
        let file = try Rule.Application.Compose.path("\(work)/patches/\(name).patch")
        do throws(File.System.Write.Atomic.Error) {
            try File(file).write.atomic(contentsOf: patch.map(Byte.init(bitPattern:)))
        } catch {
            throw .filesystem("cannot write the patch of \(name): \(error)")
        }
        changed.insert(name)
        return true
    }

    /// The lint of the checkout as it is, `rule codes lint --report`, with its report in
    /// `<work>/harnesslogs/<name>.<stage>.json`.
    func lint(_ name: Swift.String, _ stage: Swift.String) async throws(Rule::Rule.Error) -> Rule::Rule.Sweep.Lint {
        let report = "\(logs)/\(name).\(stage).json"
        Rule.Application.Sweep.remove(report)
        _ = try await tool.run(
            [rule, "codes", "lint", "--report", report],
            shown: "rule codes lint",
            in: File.Directory(try Rule.Application.Compose.path("\(fleet)/\(name)")),
            log: "\(logs)/\(name).\(stage).txt"
        )
        var json: JSON = .null
        do { json = try Rule.Application.Sweep.read(report) } catch {}
        return Rule::Rule.Sweep.Lint(report: json)
    }

    /// The part built and tested with the changed checkouts, as `rule codes sweep part` does it; its results by name.
    func part() async throws(Rule::Rule.Error) -> [Swift.String: JSON] {
        let part = Rule.Application.Sweep.Part(
            part: plan.id,
            work: work,
            rule: rule,
            platform: platform,
            configuration: command.configuration,
            untested: command.untested,
            untraited: command.untraited,
            defaults: command.defaults
        )
        do throws(Rule::Rule.Error) {
            var run = try Rule.Application.Sweep.Part.Run(part)
            try await run.go()
        } catch {
            print("the part stopped: \(error)")
        }
        var results: [Swift.String: JSON] = [:]
        for line in try Rule.Application.Sweep.lines("\(work)/results.jsonl") where results[Swift.String(line["name"])] == nil {
            results[Swift.String(line["name"])] = line
        }
        return results
    }

    /// Deleting or renaming a declaration can leave a `public import` that no public declaration uses, which the
    /// compiler refuses and no tool sees before it compiles. A changed repository that is red with only errors of
    /// that kind gets each such import lowered to a plain `import`. Whether one was.
    mutating func lower(_ results: [Swift.String: JSON]) async throws(Rule::Rule.Error) -> Swift.Bool {
        var text = ""
        for directory in ["\(work)/logs", "\(work)/composed/logs"] {
            do {
                for entry in try Rule.Application.Sweep.Graph.entries(of: directory) {
                    text += try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(directory)/\(entry)")) + "\n"
                }
            } catch {}
        }
        text = Rule::Rule.Composition.Log.plain(text)
        var lowered: [Swift.String] = []
        for name in plan.tested where changed.contains(name) && Swift.String(results[name]?["state"] ?? .null) == "red" {
            guard let imports = Rule::Rule.Sweep.Harness.unusedImports(in: text, of: name) else { continue }
            for place in imports {
                let path = try Rule.Application.Compose.path("\(fleet)/\(place.file)")
                let source = try Rule::Rule.Composition.text(at: path)
                try Rule.Application.Compose.write(Rule::Rule.Sweep.Harness.lowered(source, line: place.line), at: "\(fleet)/\(place.file)")
            }
            _ = try stage(name)
            lowered.append(name)
        }
        for name in lowered {
            after[name] = try await lint(name, "after")
        }
        if !lowered.isEmpty { print("imports lowered in: \(lowered.joined(separator: " "))") }
        return !lowered.isEmpty
    }

    /// One line for each repository the part tests in `<work>/harness-<part>.jsonl`; a change that is not kept
    /// loses its patch.
    func record(_ results: [Swift.String: JSON]) throws(Rule::Rule.Error) {
        var lines = ""
        var table: [Swift.String] = []
        for name in plan.tested {
            let result = results[name] ?? .object([("state", .string("notrun")), ("detail", .string("the part gave no result"))])
            let state = Swift.String(result["state"])
            let before = before[name] ?? .init(report: .null)
            let after = after[name] ?? before
            let interface = interfaces[name] ?? ""
            let verdict = Rule::Rule.Sweep.Harness.Verdict(
                tool: command.tool,
                before: before,
                after: after,
                changed: changed.contains(name),
                refused: refused.contains(name),
                interface: interface,
                state: state,
                detail: Swift.String(result["detail"])
            )
            let line = verdict.line(
                name: name,
                sha: heads[name] ?? "",
                tool: command.tool,
                part: plan.id,
                before: before,
                after: after,
                state: state,
                interface: interface
            )
            lines += line.serialize() + "\n"
            table.append("\(verdict.verdict)\t\(name)\t\(before.total) -> \(verdict.kept ? after.total : before.total)\t\(verdict.reason)")
            if !verdict.kept { Rule.Application.Sweep.remove("\(work)/patches/\(name).patch") }
        }
        try Rule.Application.Compose.write(lines, at: "\(work)/harness-\(plan.id).jsonl")
        for row in table.sorted() { print(row) }
    }

    /// The last line of a tool's output that is not empty.
    static func last(_ text: Swift.String) -> Swift.String {
        text.split(separator: "\n").last { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
    }
}
