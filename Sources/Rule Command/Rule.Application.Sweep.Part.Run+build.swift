import File_System
import JSON
import Process
import Rule_Composition
import Rule_Model

extension Rule.Application.Sweep.Part.Run {
    /// What the build gave: whether every repository left in it was built, the seconds it took, and its builds.
    struct Built {
        var complete: Swift.Bool
        var seconds: Swift.Int
        var rounds: Swift.Int
    }

    /// `rule codes compose --build` builds the part; when the whole part does not build, it builds each repository
    /// alone, layer by layer, and names every repository that does not build, with those that depend on it. A
    /// repository whose tests do not compile stays without them. The composition it leaves in `composed` is the one
    /// that built. The build ends at the part's deadline.
    mutating func build(fleet: Swift.String, logs: Swift.String) async throws(Rule_Model::Rule.Error) -> Built {
        let started = Swift.ContinuousClock.now
        var arguments: [Swift.String] = []
        let members = Swift.Set(plan.members)
        for name in plan.members where !removed.contains(name) {
            arguments.append("\(fleet)/\(name)")
            if !plan.tested.contains(name) || offplatform.contains(name) { arguments += ["--without-tests", name] }
        }
        for name in command.untested where members.contains(name) { arguments += ["--without-tests", name] }
        for name in command.untraited where members.contains(name) { arguments += ["--without-traits", name] }
        if command.defaults { arguments.append("--default-traits") }
        let rule = command.rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : command.rule
        let composed = "\(work)/composed"
        let log = "\(logs)/compose.log"
        let run = try await tool.run(
            [rule, "codes", "compose"] + arguments
                + ["--build", "--platform", platform, "--configuration", command.configuration, "--rounds", "\(command.rounds)", "--into", composed],
            shown: "rule codes compose --build (\(plan.members.count - removed.count) repositories)",
            in: File.Directory(try Rule.Application.Compose.path(work)),
            log: log,
            timeout: .seconds(remaining)
        )
        for line in run.text.split(separator: "\n")
        where ["round", "layer", "built in", "added", "left out"].contains(where: { line.hasPrefix($0) }) || line.contains("repositories build") {
            print(line)
        }
        var rounds = 0
        do {
            rounds = try Rule.Application.Sweep.Graph.entries(of: "\(composed)/logs")
                .filter { $0.hasPrefix("build-") && $0.hasSuffix(".log") }.count
        } catch {}
        let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
        let last = run.text.split(separator: "\n").last.map { Swift.String($0.prefix(400)) } ?? ""
        if case .signaled = run.status {
            notrun("the build did not end before the part's deadline: \(last)")
            return .init(complete: false, seconds: seconds, rounds: rounds)
        }
        let verdicts = try Rule.Application.Sweep.lines("\(composed)/results.jsonl")
        if case .exited(let code) = run.status, code > 1 || verdicts.isEmpty {
            let first = run.text.split(separator: "\n").first.map(Swift.String.init) ?? ""
            notrun("rule codes compose failed: \(first)")
            return .init(complete: false, seconds: seconds, rounds: rounds)
        }
        var complete = true
        for verdict in verdicts {
            let name = Swift.String(verdict["name"])
            let state = Swift.String(verdict["state"])
            let detail = Rule.Application.Sweep.Part.shortened(Swift.String(verdict["detail"]))
            switch state {
            case "green":
                continue

            case "red":
                if detail.hasPrefix("its tests do not ") { untested.insert(name) } else { removed.insert(name) }
                say(name, "red", detail)

            case "notrun":
                complete = false
                say(name, "notrun", detail)

            default:
                removed.insert(name)
                say(name, state, detail)
            }
        }
        print("build: \(complete ? "yes" : "no") after \(rounds) builds, \(seconds) s")
        if !complete { notrun("the build did not end") }
        return .init(complete: complete, seconds: seconds, rounds: rounds)
    }
}
