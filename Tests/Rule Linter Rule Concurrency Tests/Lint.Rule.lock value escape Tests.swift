#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        static func findings(
            _ rule: Lint.Rule,
            _ source: Swift::String,
            file: Swift::String = "Sources/Consumer/File.swift",
            files: [Swift::String: Swift::String] = [:]
        ) -> Swift::Int {
            let control = Lint.Rule.Control(
                id: "probe",
                source: source,
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: Dictionary(uniqueKeysWithValues: files.map { (Path::Path(stringLiteral: $0.key), $0.value) })
            )
            let index = control.index(tree: Parser.parse(source: source)) { Parser.parse(source: $0) }
            return rule.observe(
                Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file), index: index),
                .warning
            ).findings.count
        }
    }

    extension `Lint.Rule Tests` {
        @Suite struct `lock value escape Tests` {
            static func findings(_ source: Swift::String, files: [Swift::String: Swift::String] = [:]) -> Swift::Int {
                `Lint.Rule Tests`.findings(Lint.Rule.`lock value escape`, source, files: files)
            }

            static let box = "final class Box { var n = 0 }\n"

            @Test func `returning the protected class is a finding`() {
                #expect(Self.findings(Self.box + "func f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }") == 1)
                #expect(Self.findings(Self.box + "func f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { s in s } }") == 1)
                #expect(
                    Self.findings(Self.box + "func f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { s in let x = s; return x } }") == 1
                )
                #expect(Self.findings(Self.box + "let m = Mutex(Box())\nfunc f() -> Box { m.withLockUnchecked { (s) in return s } }") == 1)
                #expect(Self.findings(Self.box + "struct S { let m: Mutex<Box>\n func f() -> Box { self.m.withLock { $0 } } }") == 1)
            }

            @Test func `returning a package protocol that is not Sendable is a finding`() {
                #expect(Self.findings("protocol P { func run() }\nfunc f(_ lock: borrowing Lock<any P>) -> any P { lock.withLock { $0 } }") == 1)
                #expect(
                    Self.findings("protocol P: Sendable { func run() }\nfunc f(_ lock: borrowing Lock<any P>) -> any P { lock.withLock { $0 } }") == 0
                )
                #expect(
                    Self.findings(
                        "protocol P: Q { func run() }\nfunc f(_ lock: borrowing Lock<any P>) -> any P { lock.withLock { $0 } }",
                        files: ["Sources/Consumer/Q.swift": "protocol Q: Sendable { func stop() }"]
                    ) == 0
                )
            }

            @Test func `a class declared in another file is a finding`() {
                let leak = "func f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }"
                #expect(Self.findings(leak, files: ["Sources/Consumer/Box.swift": "final class Box { var n = 0 }"]) == 1)
                #expect(
                    Self.findings(
                        "func f(_ lock: borrowing Lock<Box<Int>>) -> Box<Int> { lock.withLock { $0 } }",
                        files: ["Sources/Consumer/Box.swift": "final class Box<T> { var value: T }"]
                    ) == 1
                )
                #expect(Self.findings(leak, files: ["Sources/Consumer/Box.swift": "struct Box { var n = 0 }"]) == 0)
                #expect(Self.findings(leak, files: ["Sources/Consumer/Box.swift": "final class Box: Sendable { let n = 0 }"]) == 0)
            }

            @Test func `a value read from it, a swap and a Sendable value are not`() {
                #expect(Self.findings(Self.box + "func f(_ lock: borrowing Lock<Box>) -> Int { lock.withLock { $0.n } }") == 0)
                #expect(
                    Self.findings(Self.box + "func f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { s in let old = s; s = Box(); return old } }") == 0
                )
                #expect(Self.findings("final class Box: Sendable {}\nfunc f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }") == 0)
                #expect(
                    Self.findings(
                        Self.box + "func f(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }",
                        files: ["Sources/Consumer/Box+Sendable.swift": "extension Box: @unchecked Sendable {}"]
                    ) == 0
                )
                #expect(Self.findings("func f(_ lock: borrowing Lock<Int>) -> Int { lock.withLock { $0 } }") == 0)
                #expect(Self.findings("func f(_ lock: borrowing Lock<Unknown>) -> Unknown { lock.withLock { $0 } }") == 0)
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`lock value escape`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
