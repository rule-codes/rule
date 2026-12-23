#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `c library selection`: Self {
            .`c library selection`(platform: true)
        }

        public static func `c library selection`(platform: Bool) -> Self {
            let examples: [Example]
            if platform {
                let imports: String =
                    "#if canImport(Darwin)\ninternal import Darwin\n#elseif canImport(Glibc)\ninternal import Glibc\n"
                    + "#elseif canImport(Musl)\ninternal import Musl\n#endif"
                let calls: String =
                    "func close(_ fd: Int32) -> Int32 {\n#if canImport(Darwin)\nreturn Darwin.close(fd)\n"
                    + "#elseif canImport(Glibc)\nreturn Glibc.close(fd)\n#elseif canImport(Musl)\nreturn Musl.close(fd)\n"
                    + "#else\n#error(\"unsupported\")\n#endif\n}"
                let exporting: String =
                    "#if canImport(Darwin)\n@_exported public import Darwin\n#elseif canImport(Glibc)\n"
                    + "@_exported public import Glibc\n#endif"
                let different: String =
                    "func size() -> Int {\n#if canImport(Darwin)\nreturn Darwin.a()\n#elseif canImport(Glibc)\n"
                    + "return Glibc.b()\n#elseif canImport(Musl)\nreturn Musl.b()\n#endif\n}"
                let another: String =
                    "#if canImport(Darwin)\nimport Darwin\n#elseif canImport(Glibc)\nimport Glibc\n#elseif os(Windows)\n"
                    + "import WinSDK\n#endif"
                let two = "func pause() {\n#if canImport(Darwin)\nusleep(1)\n#elseif canImport(Glibc)\nusleep(1)\n#endif\n}"
                examples = [
                    .breach("import", at: "Sources/ISO 9945 Kernel File/Flush.swift", imports),
                    .breach("qualified call", at: "Sources/ISO 9945 Kernel File/Close.swift", calls),
                    .passes("the one that exports", at: "Sources/ISO 9945 C Library/exports.swift", exporting),
                    .passes("different calls", at: "Sources/ISO 9945 Kernel/Size.swift", different),
                    .passes("with another system", at: "Tests/Support/Temporary.swift", another),
                    .passes("call on two of three libraries", at: "Tests/Support/Pause.swift", two),
                ]
            } else {
                examples = [
                    .outside(
                        "outside the platform packages",
                        at: "Sources/Clock/Clock.swift",
                        "#if canImport(Darwin)\nimport Darwin\n#elseif canImport(Glibc)\nimport Glibc\n#endif"
                    )
                ]
            }
            return Self(
                "c library selection",
                statement: "One target selects the C library for every platform package and re-exports it.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "branches of one module",
                        "the branches of this `#if` differ only in the name of the C library's module. One target selects the C library "
                            + "for every platform package and re-exports it: depend on `ISO 9945 C Library` and write its module "
                            + "`ISO_9945_C_Library` once, without the `#if`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each `#if` of a platform package whose `canImport` branches of C libraries differ only in the module's name; "
                        + "the target that re-exports the library is passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
