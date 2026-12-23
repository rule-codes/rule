#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `recorded reference`: Self {
            Self(
                "recorded reference",
                statement: "this test writes the reference it is compared with, so a wrong result becomes the right answer.",
                reason: "Keep the known answer as a literal in the test; only a person's command records one.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a call in a test file that records a snapshot or writes to a place derived from the source file's path, and an "
                        + "assignment that switches recording on",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "written beside the test",
                        at: "Tests/Fixture Tests/Schema Tests.swift",
                        "@Test func `schema`() throws {\n    let url = URL(filePath: #filePath).appending(path: \"schema.sql\")\n"
                            + "    try schema.write(to: url)\n}"
                    ),
                    .breach(
                        "by a snapshot library",
                        at: "Tests/Fixture Tests/Page Tests.swift",
                        "@Test func `page`() { assertSnapshot(of: page, as: .html, record: true) }"
                    ),
                    .passes(
                        "read only",
                        at: "Tests/Fixture Tests/Schema Tests.swift",
                        "@Test func `schema`() throws {\n    let known = try String(contentsOf: URL(filePath: #filePath))\n"
                            + "    #expect(schema == known)\n}"
                    ),
                    .passes(
                        "temporary file",
                        at: "Tests/Fixture Tests/Log Tests.swift",
                        "@Test func `saves`() throws { try log.write(to: folder); #expect(folder.count == 1) }"
                    ),
                ]
            )
        }
    }
#endif
