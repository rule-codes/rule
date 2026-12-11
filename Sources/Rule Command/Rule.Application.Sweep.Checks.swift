public import Command
import Console
import File_System
import JSON
import Package_Manager
import Process
public import Rule
import Rule_Composition
import Rule_Sweep

extension Rule.Application.Sweep {
    // UNFROZEN: the command will gain options.
    public struct Checks: Sendable, Command::Command.`Protocol` {
        public var shard: Swift.Int
        public var work: Swift.String
        public var rule: Swift.String
        public var hops: Swift.Bool

        public init(shard: Swift.Int = 1, work: Swift.String = "work", rule: Swift.String = "", hops: Swift.Bool = false) {
            self.shard = shard
            self.work = work
            self.rule = rule
            self.hops = hops
        }
    }
}

extension Rule.Application.Sweep.Checks {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "checks",
            abstract: "Run the checks allocations, validate and readme of the repositories of one shard at the sweep's heads.",
            discussion: """
                The work directory holds checks.json ({"shards": [[names]]}, which `rule codes sweep choose \
                --checks` writes), or hops.json with --hops, and heads.json. Each repository of the shard is fetched into <work>/checkfleet, \
                and two checks run in it: rule codes allocations --count --json, with one build directory for the \
                whole shard at <work>/checkbuild, rule codes ci -- package validate, and rule codes readme --check \
                --json. It writes one line for each repository to <work>/allocations-<shard>.jsonl, \
                <work>/validate-<shard>.jsonl and <work>/readme-<shard>.jsonl, in the shape \
                census record reads, and each check's output to <work>/checklogs. With --hops, on macOS, it runs the \
                hop count instead: swift build -c release, with one build directory for the whole shard at \
                <work>/hopbuild, and rule codes hops --json, with one line for each repository to \
                <work>/hops-<shard>.jsonl. The exit status is 0 when the lines are written, 2 when the work \
                directory could not be read.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
            Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program the checks run as (default: this program)."))
            Command::Command.Flag(\.hops, name: .long(.literal("hops")), help: .init(abstract: "Run the hop count of each repository instead of the two checks."))
            Command::Command.Positional<Self, Swift.Int>(\.shard, name: "shard", placeholder: "shard", help: .init(abstract: "The shard, counted from 1."))
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
        do throws(Rule::Rule.Error) {
            try await check()
        } catch {
            Console.Output.error("rule codes sweep checks: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    private func check() async throws(Rule::Rule.Error) {
        let work = try Rule.Application.Sweep.Part.absolute(self.work)
        let chosen = try Rule.Application.Sweep.read("\(work)/\(hops ? "hops" : "checks").json")
        let shards = chosen["shards"].array ?? []
        guard shard >= 1, shard <= shards.count else { throw .configuration("\(hops ? "hops" : "checks").json has no shard \(shard)") }
        let names = (shards[shard - 1].array ?? []).map { Swift.String($0) }
        let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
        let fleet = "\(work)/checkfleet"
        let logs = "\(work)/checklogs"
        let build = "\(work)/checkbuild"
        try Rule.Application.Compose.make(fleet)
        try Rule.Application.Compose.make(logs)
        let rule = rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : rule
        if hops {
            var keys: [Swift.String: Swift.String] = [:]
            for (name, key) in chosen["keys"].object ?? [] { keys[name] = Swift.String(key) }
            try await count(names, heads: heads, keys: keys, fleet: fleet, logs: logs, build: "\(work)/hopbuild", rule: rule, file: "\(work)/hops-\(shard).jsonl")
            return
        }
        let allocationsFile = "\(work)/allocations-\(shard).jsonl"
        let validateFile = "\(work)/validate-\(shard).jsonl"
        let readmeFile = "\(work)/readme-\(shard).jsonl"
        var allocations = ""
        var validate = ""
        var readme = ""
        let started = Swift.ContinuousClock.now
        for name in names {
            let sha = heads[name] ?? ""
            do throws(Rule::Rule.Error) {
                try await Rule.Application.Sweep.fetch(name, at: sha, into: fleet)
            } catch {
                try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                let lines = Rule::Rule.Sweep.Checks.notrun(name: name, sha: sha, detail: "not fetched")
                allocations += lines.allocations.serialize() + "\n"
                validate += lines.validate.serialize() + "\n"
                readme += lines.readme.serialize() + "\n"
                try Rule.Application.Compose.write(allocations, at: allocationsFile)
                try Rule.Application.Compose.write(validate, at: validateFile)
                try Rule.Application.Compose.write(readme, at: readmeFile)
                continue
            }
            let root = "\(fleet)/\(name)"
            let t0 = Swift.ContinuousClock.now
            let count = try await Self.run([rule, "codes", "allocations", "--count", "--json", "--build", build], in: root)
            try Rule.Application.Compose.write(count.out, at: "\(logs)/\(name).allocations.jsonl")
            try Rule.Application.Compose.write(count.err, at: "\(logs)/\(name).allocations.txt")
            let package = try await Self.run(
                [rule, "codes", "ci", "--", "package", "validate", "--repository", "\(Rule.organization)/\(name)", "--root", root],
                in: root
            )
            try Rule.Application.Compose.write(package.out + package.err, at: "\(logs)/\(name).validate.txt")
            let checked = try await Self.run(
                [rule, "codes", "readme", "--repository", "\(Rule.organization)/\(name)", "--check", "--json"],
                in: root
            )
            try Rule.Application.Compose.write(checked.out + checked.err, at: "\(logs)/\(name).readme.txt")
            let counted = Rule::Rule.Sweep.Checks.allocations(name: name, sha: sha, status: count.code, output: count.out, error: count.err)
            let validated = Rule::Rule.Sweep.Checks.validate(name: name, sha: sha, status: package.code, output: package.out + package.err)
            let read = Rule::Rule.Sweep.Checks.readme(name: name, sha: sha, status: checked.code, output: checked.out, error: checked.err)
            allocations += counted.serialize() + "\n"
            validate += validated.serialize() + "\n"
            readme += read.serialize() + "\n"
            try Rule.Application.Compose.write(allocations, at: allocationsFile)
            try Rule.Application.Compose.write(validate, at: validateFile)
            try Rule.Application.Compose.write(readme, at: readmeFile)
            let seconds = (Swift.ContinuousClock.now - t0).components.seconds
            print(
                "\(name): allocations \(Swift.String(counted["state"])) (\(Swift.String(counted["detail"]))), validate \(Swift.String(validated["state"])), readme \(Swift.String(read["state"])), \(seconds) s"
            )
            Rule.Application.Sweep.remove(root)
        }
        print("shard \(shard): \(names.count) repositories in \((Swift.ContinuousClock.now - started).components.seconds) s")
    }

    private func count(
        _ names: [Swift.String],
        heads: [Swift.String: Swift.String],
        keys: [Swift.String: Swift.String],
        fleet: Swift.String,
        logs: Swift.String,
        build: Swift.String,
        rule: Swift.String,
        file: Swift.String
    ) async throws(Rule::Rule.Error) {
        var lines = ""
        for name in names {
            let sha = heads[name] ?? ""
            let root = "\(fleet)/\(name)"
            let line: JSON
            do throws(Rule::Rule.Error) {
                try await Rule.Application.Sweep.fetch(name, at: sha, into: fleet)
                let built = try await Self.run(["swift", "build", "-c", "release", "--build-path", build], in: root)
                try Rule.Application.Compose.write(built.out + built.err, at: "\(logs)/\(name).hopbuild.txt")
                if built.code != 0 {
                    line = Rule::Rule.Sweep.Checks.hops(name: name, sha: sha, key: keys[name] ?? "", status: 2, output: "", error: "not built in release")
                } else {
                    let counted = try await Self.run([rule, "codes", "hops", "--json", "--build", build], in: root)
                    try Rule.Application.Compose.write(counted.out + counted.err, at: "\(logs)/\(name).hops.txt")
                    line = Rule::Rule.Sweep.Checks.hops(name: name, sha: sha, key: keys[name] ?? "", status: counted.code, output: counted.out, error: counted.err)
                }
            } catch {
                try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                line = Rule::Rule.Sweep.Checks.hops(name: name, sha: sha, key: keys[name] ?? "", status: 2, output: "", error: "not fetched")
            }
            lines += line.serialize() + "\n"
            try Rule.Application.Compose.write(lines, at: file)
            print("\(name): hops \(Swift.String(line["state"])) (\(Swift.String(line["detail"]))))")
            Rule.Application.Sweep.remove(root)
        }
    }

    static func run(
        _ program: [Swift.String],
        in directory: Swift.String
    ) async throws(Rule::Rule.Error) -> (code: Swift.Int, out: Swift.String, err: Swift.String) {
        let path = try Rule.Application.Compose.path(directory)
        return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(executable: Package.Manager.launcher, arguments: program, stdout: .pipe, stderr: .pipe, directory: path)
                )
            } catch {
                throw .process("cannot run \(program.prefix(5).joined(separator: " ")): \(error)")
            }
            let code: Swift.Int
            switch output.status {
            case .exited(let value): code = Swift.Int(value)
            case .signaled(let signal), .stopped(let signal): code = 128 + Swift.Int(signal)
            }
            return (
                code,
                Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self),
                Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
            )
        }
    }
}
