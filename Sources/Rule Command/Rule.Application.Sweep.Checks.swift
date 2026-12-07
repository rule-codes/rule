public import Command
import Console
import File_System
import JSON
import Package_Manager
import Process
import Rule_Composition
public import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep {
    /// `rule codes sweep checks`: the two checks of the repositories of one shard at the sweep's heads, the
    /// allocation counts of their public calls and their repository rules.
    public struct Checks: Sendable, Command::Command.`Protocol` {
        public var shard: Swift.Int
        public var work: Swift.String
        public var rule: Swift.String

        public init(shard: Swift.Int = 1, work: Swift.String = "work", rule: Swift.String = "") {
            self.shard = shard
            self.work = work
            self.rule = rule
        }
    }
}

extension Rule.Application.Sweep.Checks {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "checks",
            abstract: "Run the two checks, allocations and validate, of the repositories of one shard at the sweep's heads.",
            discussion: """
                The work directory holds checks.json ({"shards": [[names]]}, which `rule codes sweep choose \
                --checks` writes) and heads.json. Each repository of the shard is fetched into <work>/checkfleet, \
                and two checks run in it: rule codes allocations --count --json, with one build directory for the \
                whole shard at <work>/checkbuild, and rule codes ci -- package validate. It writes one line for \
                each repository to <work>/allocations-<shard>.jsonl and <work>/validate-<shard>.jsonl, in the shape \
                census record reads, and each check's output to <work>/checklogs. The exit status is 0 when the \
                lines are written, 2 when the work directory could not be read.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
            Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program the checks run as (default: this program)."))
            Command::Command.Positional<Self, Swift.Int>(\.shard, name: "shard", placeholder: "shard", help: .init(abstract: "The shard, counted from 1."))
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        do throws(Rule_Model::Rule.Error) {
            try await check()
        } catch {
            Console.Output.error("rule codes sweep checks: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    private func check() async throws(Rule_Model::Rule.Error) {
        let work = try Rule.Application.Sweep.Part.absolute(self.work)
        let shards = try Rule.Application.Sweep.read("\(work)/checks.json")["shards"].array ?? []
        guard shard >= 1, shard <= shards.count else { throw .configuration("checks.json has no shard \(shard)") }
        let names = (shards[shard - 1].array ?? []).map { Swift.String($0) }
        let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
        let fleet = "\(work)/checkfleet"
        let logs = "\(work)/checklogs"
        let build = "\(work)/checkbuild"
        try Rule.Application.Compose.make(fleet)
        try Rule.Application.Compose.make(logs)
        let rule = rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : rule
        let allocationsFile = "\(work)/allocations-\(shard).jsonl"
        let validateFile = "\(work)/validate-\(shard).jsonl"
        var allocations = ""
        var validate = ""
        let started = Swift.ContinuousClock.now
        for name in names {
            let sha = heads[name] ?? ""
            do throws(Rule_Model::Rule.Error) {
                try await Rule.Application.Sweep.fetch(name, at: sha, into: fleet)
            } catch {
                try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                let lines = Rule_Model::Rule.Sweep.Checks.notrun(name: name, sha: sha, detail: "not fetched")
                allocations += lines.allocations.serialize() + "\n"
                validate += lines.validate.serialize() + "\n"
                try Rule.Application.Compose.write(allocations, at: allocationsFile)
                try Rule.Application.Compose.write(validate, at: validateFile)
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
            let counted = Rule_Model::Rule.Sweep.Checks.allocations(name: name, sha: sha, status: count.code, output: count.out, error: count.err)
            let validated = Rule_Model::Rule.Sweep.Checks.validate(name: name, sha: sha, status: package.code, output: package.out + package.err)
            allocations += counted.serialize() + "\n"
            validate += validated.serialize() + "\n"
            try Rule.Application.Compose.write(allocations, at: allocationsFile)
            try Rule.Application.Compose.write(validate, at: validateFile)
            let seconds = (Swift.ContinuousClock.now - t0).components.seconds
            print("\(name): allocations \(Swift.String(counted["state"])) (\(Swift.String(counted["detail"]))), validate \(Swift.String(validated["state"])), \(seconds) s")
            Rule.Application.Sweep.remove(root)
        }
        print("shard \(shard): \(names.count) repositories in \((Swift.ContinuousClock.now - started).components.seconds) s")
    }

    /// Runs a program in `directory` and gives its exit code (128 and the signal when a signal ended it) and what it
    /// wrote on each stream.
    static func run(
        _ program: [Swift.String],
        in directory: Swift.String
    ) async throws(Rule_Model::Rule.Error) -> (code: Swift.Int, out: Swift.String, err: Swift.String) {
        let path = try Rule.Application.Compose.path(directory)
        return try await Rule.Application.Compose.blocking { () throws(Rule_Model::Rule.Error) in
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
