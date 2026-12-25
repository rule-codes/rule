#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Reason
    import Rule_Waiver

    extension Rule.Application {
        package struct Waivers: Sendable, Command::Command.`Protocol` {
            package var reasons: Swift.String
            package var json: Swift.Bool

            package init(reasons: Swift.String = Rule::Rule.Reason.file, json: Swift.Bool = false) {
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
                    parameter or a type of another package is not seen. Each place has a digest, made of its kind, its \
                    line and the exact text it is bound to: every declaration and extension of the type for a \
                    conformance and for a member's `nonisolated(unsafe)`, else the declaration that holds it. \
                    The claim of a reason is the rule that \
                    makes it safe: lock (all mutable state is used under one lock), atomic (only by atomic operations), \
                    immutable (nothing is written after sharing), owned (one holder at a time; it moves), confined (one \
                    thread or actor uses it), synchronized (what is wrapped synchronizes by itself), runtime (a check \
                    traps when the claim is wrong), upstream (a module from outside says nothing about concurrency) or caller (the caller of an API marked \
                    unsafe keeps it safe). It reports and gates nothing. --json prints instead \
                    one JSON object per place and per reason that does not count, and a last one with the number of reasons. The exit status is 0 when it ran, and 2 when it could not run.

                    \(Rule.Application.Reasons.help)
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.reasons,
                    name: .long(.literal("reasons")),
                    placeholder: "file",
                    help: .init(abstract: "The recorded reasons (default: \(Rule::Rule.Reason.file), when it is there).")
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
                let file = try Rule.Application.Compose.path(path)
                sources.append(.init(path: file, text: try Rule.Application.Rename.text(at: file)))
            }
            let places = Rule::Rule.Waiver.places(in: sources)
            let judged = Rule::Rule.Reason.Judged(
                try Rule.Application.Reasons.read(reasons, in: ".", claims: Rule::Rule.Reason.Claim.waivers),
                at: Swift.Set(places.map(\.place))
            )
            for place in places {
                if json {
                    let reason = judged.reason(at: place.place)
                    print(
                        JSON.object([
                            ("kind", .string(place.kind.rawValue)), ("file", .string(place.file.description)), ("line", .number(place.line)),
                            ("subject", .string(place.subject)), ("text", .string(place.text)), ("place", .string(place.place.name)),
                            ("digest", .string(place.place.digest.description)), ("claim", .string(reason?.claim.spelled ?? "")),
                            ("reason", .string(reason?.text ?? "")), ("fault", .string(judged.fault(at: place.place)?.spelled ?? "")),
                        ]).serialize()
                    )
                } else {
                    print("\(place.file):\(place.line)\t\(place.kind.rawValue)\t\(place.place.name)\t\(place.place.digest)\t\(judged.said(at: place.place))")
                }
            }
            for line in Rule.Application.Reasons.lines(judged, json: json) { print(line) }
            if !json {
                let explained = places.count { judged.reason(at: $0.place) != nil }
                print("\(places.count) opt-outs in \(sources.count) files, \(explained) with a reason that counts")
            }
        }
    }
#endif
