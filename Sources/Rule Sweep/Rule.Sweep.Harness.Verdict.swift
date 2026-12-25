#if Command
    package import Git
    package import JSON
    package import Rule

    extension Rule.Sweep.Harness {
        package struct Verdict: Swift.Sendable, Swift.Equatable {
            package let verdict: Swift.String
            package let reason: Swift.String
            package let rose: [Swift.String]

            package init(
                tool: Swift.String,
                before: Rule.Sweep.Lint,
                after: Rule.Sweep.Lint,
                changed: Swift.Bool,
                refused: Swift.Bool,
                interface: Swift.String,
                state: Swift.String,
                detail: Swift.String
            ) {
                let counted = before.counted
                self.rose = after.counted.filter { $0.value > (counted[$0.key] ?? 0) }.keys.sorted()
                let decided: (Swift.String, Swift.String) =
                    if refused {
                        ("unchanged", "other repositories use it; retire needs the uses of the whole fleet")
                    } else if !changed {
                        ("unchanged", "the tool changed nothing")
                    } else if !(before.complete && after.complete) {
                        ("discarded", "a lint was not measured")
                    } else if interface.hasPrefix("changed") {
                        ("discarded", "the public interface \(interface)")
                    } else if interface.hasPrefix("not compared") {
                        ("discarded", "the public interface was \(interface)")
                    } else if !["green", "excepted", "empty", "offplatform"].contains(state) {
                        ("discarded", "\(state): \(detail.prefix(300))")
                    } else if !rose.isEmpty {
                        ("discarded", "a rule rose: \(rose.joined(separator: ", "))")
                    } else if after.total >= before.total && !["rename", "conformances"].contains(tool) {
                        ("discarded", "the count did not fall")
                    } else {
                        (
                            "kept",
                            state == "offplatform" ? "built; this platform is not one of the package's" : state == "excepted" ? "built; its tests are an exception of the platform" : "built and tested"
                        )
                    }
                (self.verdict, self.reason) = decided
            }
        }
    }

    extension Rule.Sweep.Harness.Verdict {
        package var kept: Swift.Bool { verdict == "kept" }

        package func line(
            name: Swift.String,
            sha: Git.Object.ID?,
            tool: Swift.String,
            part: Swift.String,
            before: Rule.Sweep.Lint,
            after: Rule.Sweep.Lint,
            state: Swift.String,
            interface: Swift.String
        ) -> JSON {
            func rules(_ lint: Rule.Sweep.Lint) -> JSON {
                .object(lint.counted.sorted { $0.key < $1.key }.map { ($0.key, .number($0.value)) })
            }
            return .object([
                ("name", .string(name)),
                ("sha", .string(sha?.description ?? "")),
                ("tool", .string(tool)),
                ("part", .string(part)),
                ("verdict", .string(verdict)),
                ("reason", .string(reason)),
                ("before", .number(before.total)),
                ("after", .number(kept ? after.total : before.total)),
                ("tried", .number(after.total)),
                ("state", .string(state)),
                ("rose", .array(rose.map(JSON.string))),
                ("api", .string(interface)),
                ("rules_before", rules(before)),
                ("rules_after", rules(kept ? after : before)),
            ])
        }
    }
#endif
