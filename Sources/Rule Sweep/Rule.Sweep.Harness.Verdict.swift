public import JSON
public import Rule

extension Rule.Sweep.Harness {
    /// What the harness decides for one repository a part tests: kept, discarded or unchanged, with why. A change
    /// is kept when every lint was measured, the public interface stayed as it was, the part built and tested it
    /// (green, or excepted on this platform), no rule's count rose and the count of findings fell; a rename need
    /// not lower the count.
    public struct Verdict: Swift.Sendable, Swift.Equatable {
        /// `kept`, `discarded` or `unchanged`.
        public let verdict: Swift.String
        /// Why, in words.
        public let reason: Swift.String
        /// The rules whose count rose, by `"<tool> <rule>"`.
        public let rose: [Swift.String]

        /// - Parameters:
        ///   - tool: `fix`, `rename` or `retire`.
        ///   - before: The lint of the checkout at its head.
        ///   - after: The lint after the tool's change; `before` when nothing changed.
        ///   - changed: Whether the tool changed a file.
        ///   - refused: Whether a retire was refused, because other repositories use this one and the uses of the
        ///     whole fleet were not given.
        ///   - interface: What the API digester said (`Rule.Sweep.Harness.interface`), or empty when it did not run.
        ///   - state: The part's state for the repository: green, red, excepted, notbuilt or notrun.
        ///   - detail: The part's detail for it.
        public init(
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
            let decided: (Swift.String, Swift.String)
            if refused {
                decided = ("unchanged", "other repositories use it; retire needs the uses of the whole fleet")
            } else if !changed {
                decided = ("unchanged", "the tool changed nothing")
            } else if !(before.complete && after.complete) {
                decided = ("discarded", "a lint was not measured")
            } else if interface.hasPrefix("changed") {
                decided = ("discarded", "the public interface \(interface)")
            } else if interface.hasPrefix("not compared") {
                decided = ("discarded", "the public interface was \(interface)")
            } else if state != "green" && state != "excepted" {
                decided = ("discarded", "\(state): \(detail.prefix(300))")
            } else if !rose.isEmpty {
                decided = ("discarded", "a rule rose: \(rose.joined(separator: ", "))")
            } else if after.total >= before.total && tool != "rename" {
                decided = ("discarded", "the count did not fall")
            } else {
                decided = ("kept", state == "excepted" ? "built; its tests are an exception of the platform" : "built and tested")
            }
            (self.verdict, self.reason) = decided
        }
    }
}

extension Rule.Sweep.Harness.Verdict {
    /// Whether the change is kept.
    public var kept: Swift.Bool { verdict == "kept" }

    /// The line the harness writes for the repository, in the shape the harness's record and census read: the
    /// counts after are those of the change when it is kept, else those before; `tried` is the count the change
    /// reached.
    public func line(
        name: Swift.String,
        sha: Swift.String,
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
            ("sha", .string(sha)),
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
