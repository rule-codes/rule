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

        static let contained = """
            mark="RULE_BREAK_RUN=$$.$RANDOM.$RANDOM"
            export "$mark"
            "$@"
            code=$?
            started() {
              [ "$1" != "$$" ] || return 1
              local line part
              { IFS= read -r line < "/proc/$1/stat"; } 2>/dev/null || return 1
              set -- "$1" ${line##*) }
              case $2 in Z | X) return 1 ;; esac
              [ "$5" != "$$" ] || return 0
              while IFS= read -r -d "" part; do [ "$part" != "$mark" ] || return 0; done 2>/dev/null < "/proc/$1/environ"
              return 1
            }
            for round in {1..100}; do
              left=
              for entry in /proc/[0-9]*; do
                if started "${entry#/proc/}"; then left=1; kill -KILL "${entry#/proc/}" 2>/dev/null; fi
              done
              [ -n "$left" ] || break
            done
            exit "$code"
            """

        static func run(
            _ program: [Swift.String],
            script: Swift.String = Self.script,
            limits: [Swift.String] = [],
            times: Swift.String,
            contained: Swift.Bool = false
        ) async throws(Rule::Rule.Error) -> (code: Swift.Int, output: Swift.String, processor: Swift.Duration) {
            let ended = try await Rule.Application.Sweep.Lint.run(
                (contained ? ["setsid", "--wait", "bash", "-c", Self.contained, "bash"] : []) + ["bash", "-c", script, "bash", times] + limits + program
            )
            guard let processor = Rule::Rule.Limits.Cost.processor(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(times))) else {
                throw .unmeasured("bash gave no processor time for \(program.prefix(3).joined(separator: " "))")
            }
            return (ended.code, "\(ended.err)\n\(ended.out)", processor)
        }
    }
#endif
