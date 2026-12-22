package import JSON
package import Rule

extension Rule.Fork {
    package struct Eval: Swift.Sendable, Swift.Hashable {
        package var subject: Rule.Fork.Oracle.Subject
        package var platform: Swift.String
        package var declarations: Swift.Int
        package var lines: Swift.Int
        package var steps: [Rule.Fork.Eval.Step]
        package var measures: [Rule.Fork.Eval.Measure]

        package init(
            subject: Rule.Fork.Oracle.Subject,
            platform: Swift.String,
            declarations: Swift.Int,
            lines: Swift.Int,
            steps: [Rule.Fork.Eval.Step],
            measures: [Rule.Fork.Eval.Measure]
        ) {
            self.subject = subject
            self.platform = platform
            self.declarations = declarations
            self.lines = lines
            self.steps = steps
            self.measures = measures
        }
    }
}

extension Rule.Fork.Eval {
    package var green: Swift.Bool { !steps.isEmpty && steps.allSatisfy(\.passed) }

    package var json: JSON {
        .object([
            ("name", .string(subject.repository)),
            ("sha", .string(subject.revision)),
            ("state", .string(green ? "green" : "red")),
            ("upstream", .string(subject.upstream)),
            ("matches", .string(subject.matches)),
            ("platform", .string(platform)),
            ("declarations", .number(declarations)),
            ("lines", .number(lines)),
            ("steps", .array(steps.map(\.json))),
            ("measures", .array(measures.map(\.json))),
        ])
    }
}
