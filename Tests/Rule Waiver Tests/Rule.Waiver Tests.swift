#if Command
    import Rule
    import Rule_Waiver
    import Testing

    @Suite
    struct `Rule.Waiver Tests` {
        static func places(_ text: Swift.String, path: Swift.String = "Sources/A/A.swift") -> [Rule.Waiver] {
            Rule.Waiver.places(in: [.init(path: path, text: text)])
        }

        static func kinds(_ text: Swift.String, path: Swift.String = "Sources/A/A.swift") -> [Rule.Waiver.Kind] {
            places(text, path: path).map(\.kind)
        }

        @Test
        func `an unchecked conformance of a type and of an extension is listed`() {
            #expect(Self.kinds("final class A: @unchecked Sendable {}") == [.unchecked])
            #expect(Self.kinds("extension A: @retroactive @unchecked Swift.Sendable {}") == [.unchecked])
            #expect(Self.kinds("struct A: UnsafeSendable {}") == [.unchecked])
            #expect(Self.kinds("extension A: @unchecked BitwiseCopyable {}").isEmpty)
        }

        @Test
        func `words in comments, strings and disabled code are no opt-out`() {
            let text = """
                // @unchecked Sendable nonisolated(unsafe) assumeIsolated
                let message = "@unchecked Sendable, nonisolated(unsafe), @preconcurrency, unsafeBitCast"
                nonisolated struct A: Sendable {}
                #if false
                    final class B: @unchecked Sendable {}
                #endif
                """
            #expect(Self.kinds(text).isEmpty)
        }

        @Test
        func `an unsafe isolation modifier is listed on a global, a member and a local`() {
            let text = """
                nonisolated(unsafe) var global = 0
                struct A { nonisolated(unsafe) static var shared = 0 }
                func f() { nonisolated(unsafe) let value = 0 }
                """
            #expect(Self.places(text).map(\.subject) == ["global", "A", "func f"])
        }

        @Test
        func `preconcurrency is listed on an import, a declaration and a conformance`() {
            let text = """
                @preconcurrency import Dispatch
                @preconcurrency public func f(_ body: @Sendable () -> Void) {}
                extension A: @preconcurrency P {}
                """
            #expect(Self.kinds(text) == [.preconcurrency, .preconcurrency, .preconcurrency])
        }

        @Test
        func `an isolation assumption is listed where it is called, not where it is declared`() {
            let text = """
                func f() { MainActor.assumeIsolated { g() } }
                extension Executor { func assumeIsolated() {} }
                extension Actor2 { func h() { assumeIsolated { _ in } } }
                func i() { _assumeIsolated(isolation) { _ in } }
                """
            #expect(Self.places(text).map(\.line) == [1, 3, 4])
        }

        @Test
        func `a bit cast to a function type or a Sendable type is listed`() {
            let text = """
                typealias Handler = @Sendable () -> Void
                func f(_ x: Int) {
                    _ = unsafeBitCast(x, to: (() -> Void).self)
                    _ = unsafeBitCast(x, to: Handler.self)
                    _ = unsafeBitCast(x, to: (any P & Sendable).self)
                    _ = Swift.unsafeBitCast(x, to: (@Sendable (Int) -> Void)?.self)
                    _ = unsafeBitCast(x, to: (@convention(c) (Int32) -> Void).self)
                    _ = unsafeBitCast(x, to: UnsafePointer<() -> Void>.self)
                    _ = unsafeBitCast(x, to: UInt.self)
                }
                """
            #expect(Self.places(text).map(\.line) == [3, 4, 5, 6])
        }

        @Test
        func `the unsafe attributes are listed`() {
            let text = """
                @_unsafeInheritExecutor func f() async {}
                func g(@_unsafeSendable _ body: () -> Void) {}
                """
            #expect(Self.kinds(text) == [.attribute, .attribute])
        }

        @Test
        func `a manifest that leaves the check off is listed`() {
            let text = """
                // swift-tools-version: 6.4
                let a = [.swiftLanguageMode(.v5), .unsafeFlags(["-strict-concurrency=minimal"])]
                let p = Package(name: "a", swiftLanguageModes: [.v5])
                let q = Package(name: "a", swiftLanguageModes: [.v5, .v6])
                let b = [.swiftLanguageMode(.v6), .unsafeFlags(["-Ounchecked"])]
                """
            #expect(Self.kinds(text, path: "Package.swift") == [.mode, .flag, .mode])
            #expect(Self.kinds("// swift-tools-version: 5.9\n", path: "Package.swift") == [.mode])
            #expect(Self.kinds(text).isEmpty)
        }

        @Test
        func `a macro that writes an opt-out is listed`() {
            let text = """
                import SwiftSyntaxMacros
                func expansion() -> Swift.String { "extension A: @unchecked Sendable {}" }
                """
            #expect(Self.kinds(text) == [.template])
        }

        @Test
        func `a key ends when the type's text changes, in any of its files`() {
            let holder = "final class A: @unchecked Sendable { var x = 0 }"
            func keys(_ first: Swift.String, _ second: Swift.String) -> [Swift.String] {
                Rule.Waiver.places(in: [.init(path: "A.swift", text: first), .init(path: "B.swift", text: second)]).map(\.key)
            }
            #expect(keys(holder, "extension A { func f() {} }") == keys("\n\n" + holder, "extension A { func f() {} }"))
            #expect(keys(holder, "extension A { func f() {} }") != keys(holder, "extension A { func f() { x += 1 } }"))
        }

        @Test
        func `a reason names one of the safety rules`() throws {
            let reasons = try Rule.Waiver.Reason.list(parsing: #"[{"key": "a", "safety": "lock", "note": "n"}]"#)
            #expect(reasons == [.init(key: "a", safety: .lock, note: "n")])
            #expect(throws: Rule.Error.self) {
                try Rule.Waiver.Reason.list(parsing: #"[{"key": "a", "safety": "trust me", "note": "n"}]"#)
            }
        }
    }
#endif
