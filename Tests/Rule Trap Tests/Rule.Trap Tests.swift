#if Command
    import Process
    import Rule
    import Testing

    @testable import Rule_Trap

    @Suite struct `Rule.Trap Tests` {
        static func module(_ source: Swift.String) throws -> Rule.Trap.Module {
            let script = """
                directory=$(mktemp -d) && printf '%s' "$1" > "$directory/t.swift" &&
                swiftc -frontend -dump-ast -dump-ast-format json -module-name t "$directory/t.swift"
                status=$?
                rm -rf "$directory"
                exit $status
                """
            let output = try Process.Spawn.run(
                .init(
                    executable: try Process.Spawn.Executable.resolve("sh"),
                    arguments: ["-c", script, "sh", source],
                    stdout: .pipe,
                    stderr: .pipe
                )
            )
            let printed = Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
            let tree = try Rule.Trap.Node.read(printed)
            return .init(name: "t", own: true, files: [(path: tree.filename ?? "t.swift", tree: tree, text: source)])
        }

        static func places(_ source: Swift.String, answers: [Rule.Trap.Answer] = []) throws -> [Swift.String] {
            try Rule.Trap.Listing.of([module(source)], answers: answers).places.map { "\($0.kind.rawValue) \($0.code)" }
        }

        @Test func `a force unwrap, try! and as! are places, and an unwrap after a nil check is not`() throws {
            let places = try Self.places(
                """
                func g() throws {}
                func f(_ a: Int?, _ b: Any, _ c: Int?) {
                    _ = a!
                    try! g()
                    _ = b as! Int
                    guard c != nil else { return }
                    _ = c!
                }
                """
            )
            #expect(places == ["unwrap a!", "try try! g()", "cast b as! Int"])
        }

        @Test func `fatalError, precondition and assert are places, and a condition that holds is not`() throws {
            let places = try Self.places(
                """
                func f(_ a: Int, _ b: UInt8) {
                    precondition(a > 0)
                    precondition(b >= 0)
                    assert(a < 10)
                    if a == 3 { fatalError() }
                }
                """
            )
            #expect(places == ["precondition precondition(a > 0)", "assertion assert(a < 10)", "fatal fatalError()"])
        }

        @Test func `an index is a place unless a guard or the loop's range shows it is within the collection`() throws {
            let places = try Self.places(
                """
                func f(_ a: [Int], _ i: Int, _ d: [Int: Int]) {
                    _ = a[i]
                    _ = d[i]
                    for j in 0..<a.count { _ = a[j] }
                    for j in a.indices { _ = a[j] }
                    for (j, _) in a.enumerated() { _ = a[j] }
                    if i >= 0, i < a.count { _ = a[i] }
                    if !a.isEmpty { _ = a[0]; _ = a[a.count - 1] }
                    let t = [1, 2, 3]
                    _ = t[2]
                }
                """
            )
            #expect(places == ["index a[i]"])
        }

        @Test func `arithmetic and conversions are places unless the values they can have fit`() throws {
            let places = try Self.places(
                """
                func f(_ a: Int, _ b: UInt8, _ c: Double, _ d: [Int]) {
                    _ = a + 1
                    _ = -a
                    _ = a / a
                    _ = a / 2
                    _ = Int(b) * 256
                    _ = d.count + 1
                    _ = c * c
                    _ = a &+ a
                    var n = 0
                    for _ in d { n += 1 }
                    _ = UInt8(a)
                    _ = Int(c)
                    _ = UInt8(a & 0xFF)
                    _ = b + 1
                }
                """
            )
            #expect(
                places == [
                    "arithmetic a + 1", "arithmetic -a", "arithmetic a / a", "conversion UInt8(a)", "conversion Int(c)", "arithmetic b + 1",
                ]
            )
        }

        @Test func `a counter that starts at a literal and moves by one is no place, and one set from a value is`() throws {
            let places = try Self.places(
                """
                struct S {
                    var seen = 0
                    var base: Int
                    mutating func f() {
                        seen += 1
                        base += 1
                    }
                }
                """
            )
            #expect(places == ["arithmetic base += 1"])
        }

        @Test func `a bit width and a type's largest value are known`() throws {
            let places = try Self.places(
                """
                func f(_ a: UInt) {
                    _ = a / UInt(UInt.bitWidth)
                    _ = UInt(Int.max)
                    _ = UInt(a.nonzeroBitCount)
                }
                """
            )
            #expect(places == [])
        }

        @Test func `a range whose bounds can cross is a place`() throws {
            let places = try Self.places(
                """
                func f(_ a: Int, _ d: [Int]) {
                    _ = 0..<a
                    _ = 0..<d.count
                    _ = a...
                }
                """
            )
            #expect(places == ["range 0..<a"])
        }

        @Test func `a read of an unowned reference is a place`() throws {
            let places = try Self.places(
                """
                final class K {
                    unowned let other: K
                    init(_ other: K) { self.other = other }
                    func f() -> K { other }
                }
                """
            )
            #expect(places == ["unowned other"])
        }

        @Test func `a call to a function with a stated precondition is a place of the caller, and one without is not`() throws {
            let places = try Self.places(
                """
                func checked(_ a: Int) { precondition(a > 0) }
                func plain(_ a: Int) -> Int { a &+ 1 }
                func f(_ a: Int) { checked(a); _ = plain(a) }
                """
            )
            #expect(places == ["precondition precondition(a > 0)", "call checked(a)"])
        }

        @Test func `a closure, a protocol requirement, an overridable method and unrecorded code are places`() throws {
            let places = try Self.places(
                """
                protocol P { func need() }
                open class C { public init() {}; open func over() {} }
                func f(_ g: () -> Void, _ p: any P, _ c: C, _ a: [Int]) {
                    g()
                    p.need()
                    c.over()
                    _ = a.count
                    _ = a.sorted()
                }
                """
            )
            #expect(places == ["unseen g()", "unseen p.need()", "unseen c.over()"])
        }

        @Test func `an index found by a search, a removed suffix and a delegating initializer are no places`() throws {
            let places = try Self.places(
                """
                struct S {
                    var a: Int
                    init(_ a: Int) { self.a = a }
                    init() { self.init(1) }
                }
                func f(_ t: Substring, _ a: [Int]) {
                    if let i = a.lastIndex(of: 1) { _ = a[..<i]; _ = a[a.index(after: i)...] }
                    var u = t
                    if u.hasSuffix(".git") { u.removeLast(4) }
                    _ = a.dropLast()
                }
                """
            )
            #expect(places == [])
        }

        @Test func `a recorded answer ends when the code under the place changes`() throws {
            let source = "func f(_ a: Int) -> Int { a + 1 }"
            let listing = try Rule.Trap.Listing.of([Self.module(source)])
            let key = try #require(listing.places.first?.key)
            let answers = [Rule.Trap.Answer(key: key, safe: true, reason: "the caller bounds a")]
            #expect(try Self.places(source, answers: answers) == [])
            #expect(try Self.places("func f(_ a: Int) -> Int { _ = a; return a + 1 }", answers: answers) == ["arithmetic a + 1"])
        }

        @Test func `a precondition an answer records reaches the callers, and the answer ends when the callee changes`() throws {
            let source = "func low(_ a: [Int]) -> Int { a[0] }\nfunc f(_ a: [Int]) -> Int { low(a) }"
            let key = try #require(try Rule.Trap.Listing.of([Self.module(source)]).places.first?.key)
            let answers = [Rule.Trap.Answer(key: key, safe: false, reason: "a holds an element")]
            #expect(try Self.places(source, answers: answers) == ["index a[0]", "call low(a)"])
        }

        @Test func `an answers file holds one object a line, each with a key and a reason`() throws {
            let answers = try Rule.Trap.Answer.read("{\"key\":\"ab\",\"safe\":true,\"reason\":\"bounded\"}\n")
            #expect(answers == [.init(key: "ab", safe: true, reason: "bounded")])
            #expect(throws: Rule.Error.self) { try Rule.Trap.Answer.read("{\"key\":\"ab\"}") }
        }
    }
#endif
