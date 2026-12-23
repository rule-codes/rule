#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `comment in source`: Self {
            .`comment in source`(fork: false)
        }

        public static var `comment in source in fork`: Self {
            .`comment in source`(fork: true)
        }

        public static func `comment in source`(fork: Bool) -> Self {
            var examples: [Example] = []
            if fork {
                examples = [
                    .passes(
                        "in fork upstream licence header",
                        at: "Sources/Fork Core/Value.swift",
                        "//===--- Value.swift ---===//\n//\n// Copyright (c) 2014 - 2020 Apple Inc. and the Swift project authors\n"
                            + "// Licensed under Apache License v2.0 with Runtime Library Exception\n//\n//===---===//\n\n"
                            + "// Changed by rule-forks: the value is stored directly.\n\nstruct Value {}"
                    ),
                    .passes(
                        "in fork mit header",
                        at: "Sources/Fork Core/Value.swift",
                        "// Copyright (c) 2019 Sergej Jaskiewicz\n// SPDX-License-Identifier: MIT\n\nstruct Value {}"
                    ),
                    .breach(
                        "in fork leading narration",
                        at: "Sources/Fork Core/Value.swift",
                        count: 2,
                        "// Value.swift\n// Created on 15.10.2019.\n\nstruct Value {}"
                    ),
                    .breach(
                        "in fork header attached to the code",
                        at: "Sources/Fork Core/Value.swift",
                        "// Copyright (c) 2019 Sergej Jaskiewicz\nstruct Value {}"
                    ),
                    .breach(
                        "in fork licence comment below the code",
                        at: "Sources/Fork Core/Value.swift",
                        "struct Value {}\n\n// Copyright (c) 2019 Sergej Jaskiewicz\n\nstruct Other {}"
                    ),
                ]
            }
            examples += [
                .breach(
                    "line",
                    at: "Sources/Structure Core/Value.swift",
                    "// Implementation note\nstruct Value {}"
                ),
                .breach(
                    "documentation",
                    at: "Sources/Structure Core/Value.swift",
                    count: 2,
                    "/// A value.\n/** A block. */\nstruct Value {}"
                ),
                .passes(
                    "disclosure markers",
                    at: "Sources/Structure Core/Value.swift",
                    "// SAFETY: Allocated once.\n// and never freed.\n"
                        + "// WHEN TO REMOVE: When the compiler lands it.\n// REMOVE-WHEN: Fixed upstream.\n"
                        + "// TRACKING: rule-codes/toolchain-issues#1\n// UNFROZEN: a registry that gains codes.\nstruct Value {}"
                ),
                .passes(
                    "the invariant of nonisolated unsafe",
                    at: "Sources/Structure Core/Value.swift",
                    "// WHY: Written once, before any task starts.\nnonisolated(unsafe) var table: [Int] = []\n"
                        + "// Read on the main thread only.\n// SAFETY: the main thread writes it.\n"
                        + "nonisolated(unsafe) let cache = Cache()"
                ),
                .passes(
                    "the standard of a declaration",
                    at: "Sources/Structure Core/Value.swift",
                    "// SOURCE: POSIX.1-2024, send, MSG_NOSIGNAL\npublic static let noSignal = 1"
                ),
                .breach(
                    "why marker",
                    at: "Sources/Structure Core/Value.swift",
                    "// WHY: Routine narration.\nstruct Value {}"
                ),
                .breach(
                    "marker near miss",
                    at: "Sources/Structure Core/Value.swift",
                    count: 3,
                    "// Safety: lower case\n// SAFETY: ok\n\n// detached\n/* SAFETY: block */\nstruct Value {}"
                ),
                .breach(
                    "block and trailing",
                    at: "Sources/Structure Core/Value.swift",
                    count: 2,
                    "/* block */\nlet value = 1 // trailing"
                ),
                .passes(
                    "directive",
                    at: "Sources/Structure Core/Value.swift",
                    "// swift-linter:disable:next comment in source\nstruct Value {}"
                ),
                .passes(
                    "engine directives",
                    at: "Sources/Structure Core/Value.swift",
                    "// swift-format-ignore: NeverUseForceTry\nlet value = try! load()\n"
                        + "// swiftlint:disable:next force_try\nlet other = try! load()\n"
                        + "// swift-format-ignore-file"
                ),
                .passes(
                    "directive reason",
                    at: "Sources/Structure Core/Value.swift",
                    "func f() {\n    // swift-linter:disable:next do throws for typed catch\n    // REASON: Task.sleep throws "
                        + "untyped\n    try await Task.sleep(for: .seconds(1))\n}"
                ),
                .breach(
                    "reason without directive",
                    at: "Sources/Structure Core/Value.swift",
                    "// REASON: no directive above\nstruct Value {}"
                ),
                .breach(
                    "reason after a blank line",
                    at: "Sources/Structure Core/Value.swift",
                    "// swift-linter:disable:next comment in source\n\n// REASON: detached\nstruct Value {}"
                ),
                .passes(
                    "linter tools version",
                    at: "Sources/Structure Core/Lint.swift",
                    "// swift-linter-tools-version: 0.1\nimport Lint"
                ),
                .breach(
                    "linter tools version below the first line",
                    at: "Sources/Structure Core/Lint.swift",
                    "import Lint\n// swift-linter-tools-version: 0.1\nlet value = 1"
                ),
                .passes(
                    "string",
                    at: "Sources/Structure Core/Value.swift",
                    "let text = \"// not a comment\""
                ),
                .passes(
                    "ceiling of a counted call",
                    at: "Tests/Allocations/Structure Core/Allocations+Value Tests.swift",
                    "extension Allocations {\n    // CEILING: The stream keeps the iterator in one object.\n"
                        + "    //   It is part of the stream the caller asks for.\n    @Test\n    func `count`() {}\n}"
                ),
                .breach(
                    "ceiling outside counted calls",
                    at: "Tests/Structure Core Tests/Value Tests.swift",
                    "// CEILING: Not a counted call.\nstruct Value {}"
                ),
                .passes(
                    "verify diagnostics in tests",
                    at: "Tests/Typechecking/InvalidCoordinateScaling.swift",
                    "// expected-error@+1 {{cannot convert}}\nlet invalid = Time.Coordinate.reference * 2\n"
                        + "let other = value + 1 // expected-warning {{unused}}\n"
                        + "//expected-note 2 {{declared here}}\nlet third = 3 // expected-remark{{remark}}"
                ),
                .breach(
                    "verify diagnostics outside tests",
                    at: "Sources/Structure Core/Value.swift",
                    "// expected-error {{cannot convert}}\nstruct Value {}"
                ),
                .breach(
                    "verify near miss",
                    at: "Tests/Typechecking/Value.swift",
                    count: 2,
                    "// expected-errors are listed below\n// expected-error {{a}}\n// and its note\nstruct Value {}"
                ),
                .breach(
                    "test",
                    at: "Tests/Structure Core Tests/Value.swift",
                    "// Test note\nstruct Value {}"
                ),
            ]
            return Self(
                "comment in source",
                statement: "sources carry no comments (`//`, `///`, `/* */`, `/** */`); names, types and tests carry the meaning.",
                reason: "Admitted: the disclosure lines the skills require (`// SAFETY:`, `// TRACKING:`, `// WHEN TO REMOVE:`, "
                    + "`// REMOVE-WHEN:`, `// UNFROZEN:`, the reason a public type stays unfrozen that census reads, and `// "
                    + "SOURCE: <document>, <section>`, the standard a declaration follows, with their continuation lines), `// "
                    + "swift-linter:` directives with their `// REASON:` line, and the `// swift-format-ignore` and `// "
                    + "swiftlint:` directives the source gate's other engines read, the `// swift-linter-tools-version:` header "
                    + "on the first line of a file, under Tests/ the `// expected-error`, `// expected-warning`, `// "
                    + "expected-note` and `// expected-remark` lines the compiler's -verify mode reads, and in a counted call "
                    + "under Tests/Allocations the `// CEILING:` line that says why its count is what it is (`--fix` writes a "
                    + "`///` comment of a counted test as one). This checks that a comment is one of these, not that what it "
                    + "says is true. In a fork, the comments at the top of a file before its first blank line are admitted when "
                    + "one of them names a copyright or a licence: the header a file from the upstream keeps, and the notice "
                    + "that a changed file of an Apache 2.0 upstream carries.",
                basis: .judgement("SOURCE-NO-COMMENTS"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every comment in a file under Sources/ or Tests/; the admitted disclosure and directive lines, and in a fork "
                        + "a licence header, are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
