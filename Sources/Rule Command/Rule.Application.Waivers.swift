#if Command
    package import Command
    import Console
    import JSON
    import Process
    package import Rule
    import Rule_Waiver

    extension Rule.Application {
        package struct Waivers: Sendable, Command::Command.`Protocol` {
            package var reasons: Swift.String
            package var json: Swift.Bool

            package init(reasons: Swift.String = "", json: Swift.Bool = false) {
                self.reasons = reasons
                self.json = json
            }
        }
    }

    extension Rule.Application.Waivers {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "waivers",
                abstract: "List each place where the package's own code opts out of the compiler's check for data races.",
                discussion: """
                    Run it in a package directory (rule-codes/Issues#119). It reads the Swift files git holds here, \
                    tests and manifests included, and lists: an `@unchecked` conformance (and `UnsafeSendable`), \
                    `nonisolated(unsafe)`, `@preconcurrency`, a call of `assumeIsolated`, an `unsafeBitCast` to a \
                    function type that is no C function pointer or to a type that names Sendable, the underscored \
                    unsafe concurrency attributes, a language mode or compiler flag of a manifest that leaves the \
                    check off, and an opt-out a macro writes. It reads syntax, not types: a cast through a generic \
                    parameter or a type of another package is not seen. Each place has a key, made of its kind, its \
                    line and the exact text it is bound to: every declaration and extension of the type for a \
                    conformance and for a member's `nonisolated(unsafe)`, else the declaration that holds it. \
                    --reasons reads recorded reasons, `[{"key": …, "safety": …, "note": …}]`, where safety is the rule that \
                    makes it safe: lock (all mutable state is used under one lock), atomic (only by atomic operations), \
                    immutable (nothing is written after sharing), owned (one holder at a time; it moves), confined (one \
                    thread or actor uses it), synchronized (what is wrapped synchronizes by itself), runtime (a check \
                    traps when the claim is wrong), upstream (a module from outside says nothing about concurrency) or caller (the caller of an API marked \
                    unsafe keeps it safe); a \
                    reason whose key no place has any more has ended and is named. It reports and gates nothing. --json prints instead \
                    one JSON object per place. The exit status is 0 when it ran, and 2 when it could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.reasons,
                    name: .long(.literal("reasons")),
                    placeholder: "file",
                    help: .init(abstract: "A JSON file of recorded reasons.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per place.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                try await report()
                code = 0
            } catch {
                Console.Output.error("rule codes waivers: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func report() async throws(Rule::Rule.Error) {
            let listed = try await Rule.Application.Sweep.Lint.run(["git", "ls-files", "-z", "--", "*.swift"])
            guard listed.code == 0 else { throw .process("git ls-files failed: \(listed.err.suffix(800))") }
            var sources: [Rule::Rule.Waiver.Source] = []
            for path in listed.out.split(separator: "\0").map(Swift.String.init).sorted() {
                sources.append(.init(path: path, text: try Rule.Application.Rename.text(at: Rule.Application.Compose.path(path))))
            }
            let recorded =
                reasons.isEmpty
                ? []
                : try Rule::Rule.Waiver.Reason.list(
                    parsing: try Rule.Application.Rename.text(at: Rule.Application.Compose.path(reasons))
                )
            let byKey = Swift.Dictionary(recorded.map { ($0.key, $0) }) { first, _ in first }
            let places = Rule::Rule.Waiver.places(in: sources)
            for place in places {
                let reason = byKey[place.key]
                if json {
                    print(
                        JSON.object([
                            ("kind", .string(place.kind.rawValue)), ("file", .string(place.file)), ("line", .number(place.line)),
                            ("subject", .string(place.subject)), ("text", .string(place.text)), ("key", .string(place.key)),
                            ("safety", .string(reason?.safety.rawValue ?? "")), ("note", .string(reason?.note ?? "")),
                        ]).serialize()
                    )
                } else {
                    let why = reason.map { "\($0.safety.rawValue): \($0.note)" } ?? "no reason"
                    print("\(place.file):\(place.line)\t\(place.kind.rawValue)\t\(place.subject)\t\(place.key)\t\(why)")
                }
            }
            let keys = Swift.Set(places.map(\.key))
            for reason in recorded where !keys.contains(reason.key) {
                Console.Output.error("rule codes waivers: the reason \(reason.key) has ended: no place has this text\n")
            }
            if !json {
                let explained = places.count { byKey[$0.key] != nil }
                print("\(places.count) opt-outs in \(sources.count) files, \(explained) with a recorded reason")
            }
        }
    }
#endif
