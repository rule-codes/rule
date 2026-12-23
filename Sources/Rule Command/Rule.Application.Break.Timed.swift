#if Command
    import Rule
    import Rule_Limits

    extension Rule.Application.Break {
        enum Timed {}
    }

    extension Rule.Application.Break.Timed {
        static let script = """
            times=$1; shift
            LC_NUMERIC=C TIMEFORMAT='%3U %3S'
            { time "$@" 2>&3; } 3>&2 2>"$times"
            """

        static func run(
            _ program: [Swift.String],
            script: Swift.String = Self.script,
            limits: [Swift.String] = [],
            times: Swift.String
        ) async throws(Rule::Rule.Error) -> (code: Swift.Int, output: Swift.String, processor: Swift.Duration) {
            let ended = try await Rule.Application.Sweep.Lint.run(["bash", "-c", script, "bash", times] + limits + program)
            guard let processor = Rule::Rule.Limits.Cost.processor(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(times))) else {
                throw .unmeasured("bash gave no processor time for \(program.prefix(3).joined(separator: " "))")
            }
            return (ended.code, "\(ended.err)\n\(ended.out)", processor)
        }
    }
#endif
