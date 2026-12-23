#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `untyped throws`: Self {
            Self(
                "untyped throws",
                statement: "bare `throws` erases the error type.",
                reason: "Use `throws(SpecificError)` so callers know which errors are possible at compile time and the error "
                    + "path stays exhaustive. Untyped throws boxes the error as `any Error`, which the rule.codes "
                    + "convention forbids. `@Test` and `@Suite`-member declarations and every file of a test target (under "
                    + "`Tests/`) are exempt (#16 Option C ledger, Entry III.c — a test rethrows to the runner and has no "
                    + "API surface). `throws(any Error)` is the same thing spelled out, and is reported the same way. On a `do` "
                    + "it is not: `do throws(any Swift.Error)` has no caller and states that the callee is untyped.",
                basis: .judgement("API-ERR-001"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `throws` with no type or with `any Error`; test files, test declarations and the protocol witnesses "
                        + "that the language forces, and `do throws(any Error)`, are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bare function",
                        at: "Sources/Throws Consumer/BareThrows.swift",
                        "func read() throws {}"
                    ),
                    .passes(
                        "concrete function",
                        at: "Sources/Throws Consumer/TypedThrows.swift",
                        "func read() throws(Read.Error) {}"
                    ),
                    .breach(
                        "existential error",
                        at: "Sources/Throws Consumer/ExistentialError.swift",
                        "func read() throws(any Error) {}"
                    ),
                    .passes(
                        "existential do clause",
                        at: "Sources/Throws Consumer/ExistentialDo.swift",
                        "func run() { do throws(any Swift.Error) { try load() } catch { handle(error) } }"
                    ),
                    .breach(
                        "bare do clause",
                        at: "Sources/Throws Consumer/BareDo.swift",
                        "func run() { do throws { try load() } catch { handle(error) } }"
                    ),
                    .passes(
                        "decoding container witness",
                        at: "Sources/Throws Consumer/DecodingContainer.swift",
                        "struct Box: SingleValueDecodingContainer { func decode<T: Decodable>(_ type: T.Type) throws -> T { fatalError() } }"
                    ),
                    .passes(
                        "macro witness",
                        at: "Sources/Throws Consumer/MacroWitness.swift",
                        "public struct Expand: MemberMacro { public static func expansion() throws -> [DeclSyntax] { [] } }"
                    ),
                    .passes(
                        "test target helper",
                        at: "Tests/Throws Consumer Tests/Support.swift",
                        "func withDatabase(_ body: (Database) throws -> Void) throws {}"
                    ),
                    .breach(
                        "test support target",
                        at: "Sources/Throws Consumer Test Support/Support.swift",
                        count: 2,
                        "public func withDatabase(_ body: (Database) throws -> Void) throws {}"
                    ),
                    .passes(
                        "encodable witness",
                        at: "Sources/Throws Consumer/EncodableWitness.swift",
                        "extension Value: Encodable { "
                            + "func encode(to encoder: any Encoder) throws {} }"
                    ),
                ]
            )
        }
    }
#endif
