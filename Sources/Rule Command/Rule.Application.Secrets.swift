#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Object_Code
    import Process
    package import Rule

    extension Rule.Application {
        package struct Secrets: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String
            package var all: Swift.Bool
            package var json: Swift.Bool

            package init(build: Swift.String = ".build", all: Swift.Bool = false, json: Swift.Bool = false) {
                self.build = build
                self.all = all
                self.json = json
            }
        }
    }

    extension Rule.Application.Secrets {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "secrets",
                abstract: "Say where a release build takes a step that depends on a secret.",
                discussion: """
                    Run it in a package directory after `swift build -c release`, on Linux or macOS. It reads the x86-64 \
                    and arm64 ELF and arm64 Mach-O object files of the release build, the package's and its dependencies', \
                    and builds nothing.

                    A function states its secret inputs with CPU.Secret of rule-codes/cpu, at its start: \
                    `let key = CPU.Secret.mark(key)` for a word, `CPU.Secret.mark(key.span.bytes)` for the bytes an array \
                    holds. A mark adds no instruction: it records in a section that the linker leaves out which register \
                    holds the secret. `CPU.Secret.release`, of the same shape, states that a value, such as a finished \
                    signature, is no longer secret; each release that a secret reached is shown.

                    From each mark in a function of the package it follows the secret through registers, the stack and \
                    memory, and through every call into the package and the packages below it. It names, with function and \
                    line: a branch on a secret, a memory address made from a secret, and a division or a copy whose \
                    time depends on a secret. A branch of which one side only stops the program is named as a trap and \
                    does not fail the check: no run that ends well takes that side. What it cannot follow is named as \
                    unknown and never passes: a call outside the build (the standard library, the C library) or through \
                    a pointer that is given a secret, a pointer with too many origins, a write to the stack without a \
                    visible bound (after it everything above counts as secret, so what follows may be a false alarm), an \
                    instruction it does not know. A function whose result may still hold a secret is said to; its \
                    callers are checked only where they hold a mark of their own.

                    It does not see: speculative execution; power, heat and radiation; the time of a multiplication, \
                    which some processors shorten for small numbers; a compiler of another version or with other options, \
                    whose code can differ, so it holds only for this build; which code runs after a branch on a secret, \
                    beyond naming the branch; two arguments that point to the same memory; a function no mark reaches; \
                    and the steps of async functions after they suspend.

                    --all shows the marked functions of every package of the build. --json prints one JSON object per \
                    package shown (package, marked, leaks, unknown, traps, releases, clean), then one per finding \
                    (function, kind, in, line). The exit status is 0 when nothing leaks and nothing is unknown, also when \
                    the package marks no secret; 1 when something does; 2 when the objects could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.build,
                    name: .long(.literal("build")),
                    placeholder: "directory",
                    help: .init(abstract: "The build directory (default: .build).")
                )
                Command::Command.Flag(
                    \.all,
                    name: .long(.literal("all")),
                    help: .init(abstract: "Show the marked functions of every package of the build.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per package shown, then one per finding.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                code = try await report() ? 0 : 1
            } catch {
                Console.Output.error("rule codes secrets: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func report() async throws(Rule::Rule.Error) -> Swift.Bool {
            let root: File.Path
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(".")
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
            let package = "\(root)".split(separator: "/").last.map(Swift.String.init) ?? ""
            let objects = try Rule.Application.Allocations.objects(under: "\(build)/out/Intermediates.noindex")
            guard !objects.isEmpty else {
                throw .configuration("no release object files under \(build)/out/Intermediates.noindex: run swift build -c release first")
            }
            guard objects.contains(where: { Rule.Application.Allocations.package(of: $0.label) == package }) else {
                throw .configuration("no object file under \(build)/out/Intermediates.noindex belongs to a package named as this directory, \(package)")
            }
            let verdicts: [`Object Code`.Secret.Verdict]
            do throws(`Object Code`.Error) {
                verdicts = try `Object Code`.Secret.verdicts(reading: objects)
            } catch {
                throw .filesystem("cannot read the object files: \(error)")
            }
            let owned = Swift.Dictionary(grouping: verdicts) { Rule.Application.Allocations.package(of: $0.object) }
            let shown = all ? Swift.Set(owned.keys).union([package]).sorted() : [package]
            let mangled = shown.flatMap { owned[$0] ?? [] }.flatMap { verdict in
                [verdict.function] + verdict.findings.flatMap { [$0.function] + Entry.symbols($0.kind) }
            }
            let names = try await Rule.Application.Coverage.demangle(Swift.Array(Swift.Set(mangled)))
            for name in shown {
                let verdicts = owned[name] ?? []
                for line in Self.lines(name, verdicts, names: names, json: json) { print(line) }
            }
            return shown.allSatisfy { (owned[$0] ?? []).allSatisfy(\.isClean) }
        }
    }

    extension Rule.Application.Secrets {
        static func lines(
            _ package: Swift.String,
            _ verdicts: [`Object Code`.Secret.Verdict],
            names: [Swift.String: Swift.String],
            json: Swift.Bool
        ) -> [Swift.String] {
            let entries = verdicts.map { verdict in (verdict: verdict, entries: Entry.entries(verdict, names: names)) }
            func count(_ kinds: Entry.Kind...) -> Swift.Int {
                entries.reduce(0) { $0 + $1.entries.count { kinds.contains($0.kind) } }
            }
            let leaks = count(.branch, .address, .time)
            let clean = verdicts.count(where: \.isClean)
            if json {
                let head = JSON.object([
                    ("package", .string(package)), ("marked", .number(verdicts.count)), ("leaks", .number(leaks)),
                    ("unknown", .number(count(.unknown))), ("traps", .number(count(.trap))), ("releases", .number(count(.release))),
                    ("clean", .number(clean)),
                ])
                return [head.serialize()]
                    + entries.flatMap { verdict, entries in
                        entries.map { entry in
                            JSON.object([
                                ("function", .string(names[verdict.function] ?? verdict.function)), ("kind", .string(entry.kind.rawValue)),
                                ("in", .string(entry.function)), ("line", .string(entry.line)), ("what", .string(entry.what)),
                            ]).serialize()
                        }
                    }
            }
            var lines = [
                "\(package): \(verdicts.count) functions take a secret; \(leaks) steps depend on it "
                    + "(branch \(count(.branch)), address \(count(.address)), time \(count(.time))); \(count(.unknown)) unknown; "
                    + "\(count(.trap)) traps; \(count(.release)) releases; \(clean) clean"
            ]
            for (verdict, entries) in entries {
                let returned = verdict.escapes ? " [its result may hold a secret, and its callers are not checked]" : ""
                lines.append((names[verdict.function] ?? verdict.function) + returned)
                lines += entries.map { "    \($0.kind.rawValue) \($0.line) in \($0.function)" + ($0.what.isEmpty ? "" : ": \($0.what)") }
            }
            return lines
        }
    }
#endif
