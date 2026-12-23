#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `platform one system`: Self {
            .`platform one system`(standard: true)
        }

        public static func `platform one system`(standard: Bool) -> Self {
            let examples: [Example]
            if standard {
                let member = "extension Flush {\n#if canImport(Darwin)\npublic static func fullFsync(fd: Int32) {}\n#endif\n}"
                let extended: String =
                    "#if canImport(Glibc) || canImport(Musl)\nextension Advice {\n"
                    + "public static var hugePage: Self { .init() }\n}\n#endif"
                let selection: String =
                    "#if canImport(Darwin)\npublic func size() -> Int { 1 }\n#elseif canImport(Glibc)\n"
                    + "public func size() -> Int { 2 }\n#endif"
                examples = [
                    .breach("public member for one system", at: "Sources/ISO 9945 Kernel File/Flush.swift", member),
                    .breach("public extension for one system", at: "Sources/ISO 9945 Kernel Memory/Advice.swift", extended),
                    .passes("selection of the C library", at: "Sources/ISO 9945 Kernel/Size.swift", selection),
                    .passes(
                        "with its source",
                        at: "Sources/ISO 9945 Kernel Socket/Flags.swift",
                        "#if os(Linux)\n// SOURCE: POSIX.1-2024, send, MSG_NOSIGNAL\npublic static let noSignal = 1\n#endif"
                    ),
                    .passes(
                        "internal declaration",
                        at: "Sources/ISO 9945 Kernel File/Clone.swift",
                        "#if os(macOS)\nfunc clone() {}\n#endif"
                    ),
                    .passes(
                        "every system but one",
                        at: "Sources/ISO 9945 Kernel Process/Fork.swift",
                        "#if !os(Windows)\npublic func fork() {}\n#endif"
                    ),
                ]
            } else {
                examples = [
                    .outside(
                        "in a package of one system",
                        at: "Sources/Darwin Kernel File/Flush.swift",
                        "#if canImport(Darwin)\npublic func fullFsync() {}\n#endif"
                    )
                ]
            }
            return Self(
                "platform one system",
                statement: "the standard's package offers what every system offers.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "one system only",
                        "the standard's package offers what every system offers. `‹name›` exists only under `‹condition›`; move it to the "
                            + "package of that system, or, where the standard defines it and one system lacks it, name the standard on it: "
                            + "`// SOURCE: <document>, <section>`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the public declarations of a standard's library sources that stand under one system only; a declaration with its "
                        + "source and one that every other branch also has are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
