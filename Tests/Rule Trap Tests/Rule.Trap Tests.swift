#if Command
    import Process
    import Rule
    import Testing

    @testable import Rule_Trap

    @Suite struct `Rule.Trap Tests` {
        static func module(_ source: Swift.String, over lower: Swift.String = "", named name: Swift.String = "t") throws -> Rule.Trap.Module {
            let script = """
                directory=$(mktemp -d) && printf '%s' "$1" > "$directory/t.swift" && printf '%s' "$2" > "$directory/low.swift" &&
                (cd "$directory" && swiftc -emit-module -parse-as-library -module-name low low.swift) &&
                swiftc -frontend -dump-ast -dump-ast-format json -module-name "$3" -I "$directory" "$directory/t.swift"
                status=$?
                rm -rf "$directory"
                exit $status
                """
            let output = try Process.Spawn.run(
                .init(
                    executable: try Process.Spawn.Executable.resolve("sh"),
                    arguments: ["-c", script, "sh", source, lower, name],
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

        @Test func `a call into another package is a place when its argument can trap there, and not for a trap of the callee's own`() throws {
            let source = """
                public func element(_ a: [Int], _ i: Int) -> Int { a[i] }
                public func through(_ a: [Int], _ i: Int) -> Int { element(a, i) }
                public func own(_ a: [Int]) -> Int { let b = a.reduce(0, &+); return b + 1 }
                public func stated(_ a: Int) { precondition(a > 0) }
                """
            let low = try Self.module(source, named: "low")
            let user = try Self.module(
                "import low\nfunc g(_ a: [Int], _ i: Int) { _ = element(a, i); _ = through(a, i); _ = own(a); stated(i) }",
                over: source
            )
            let listing = Rule.Trap.Listing.of([.init(name: "low", own: false, files: low.files), user])
            #expect(listing.places.map(\.code) == ["element(a, i)", "through(a, i)", "stated(i)"])
        }

        @Test func `an index that a loop moves behind each hit stays within the collection`() throws {
            let places = try Self.places(
                """
                func f(_ a: [Int], _ t: Substring) {
                    var start = a.startIndex
                    while let end = a[start...].firstIndex(of: 0) {
                        _ = a[start..<end]
                        start = a.index(after: end)
                    }
                    var next = 0
                    while next + 1 < a.count {
                        _ = a[next]
                        let copy = next
                        _ = a[copy]
                        next += 2
                    }
                    if let found = t.firstRange(of: "://") { _ = t[found.upperBound...] }
                }
                """
            )
            #expect(places == [])
        }

        @Test func `an index a loop moves on without a bound, and a slice read by its count, are places`() throws {
            let places = try Self.places(
                """
                func f(_ a: [Int], _ s: ArraySlice<Int>) {
                    var start = a.startIndex
                    while let end = a[start...].firstIndex(of: 0) { start = end + 2 }
                    for i in 0..<s.count { _ = s[i] }
                    if !s.isEmpty { _ = s[0] }
                    for i in s.indices { _ = s[i] }
                }
                """
            )
            #expect(places == ["index a[start...]", "index s[i]", "index s[0]"])
        }

        @Test func `a continuation resumed once on each path is no place, and one that can be resumed twice is`() throws {
            let places = try Self.places(
                """
                final class Box { var kept: CheckedContinuation<Int, Never>? }
                func once(_ x: Bool) async -> Int {
                    await withCheckedContinuation { c in if x { c.resume(returning: 1); return }; c.resume(returning: 2) }
                }
                func twice() async -> Int { await withCheckedContinuation { c in c.resume(returning: 3); c.resume(returning: 4) } }
                func looped() async -> Int { await withCheckedContinuation { c in for _ in 0..<2 { c.resume(returning: 5) } } }
                func maybe(_ x: Bool) async -> Int {
                    await withCheckedContinuation { c in if x { c.resume(returning: 6) }; c.resume(returning: 7) }
                }
                func each(_ a: [Int]) async -> Int { await withCheckedContinuation { c in a.forEach { _ in c.resume(returning: 8) } } }
                func stored(_ x: Box) async -> Int { await withCheckedContinuation { c in x.kept = c; c.resume(returning: 9) } }
                """
            )
            #expect(!places.contains("unseen c.resume(returning: 1)"))
            for number in [4, 5, 7, 8, 9] { #expect(places.contains("unseen c.resume(returning: \(number))")) }
        }

        @Test func `a step by one below a bound is no place, and a step at the bound or without one is`() throws {
            let places = try Self.places(
                """
                struct Slot: Comparable {
                    var raw: UInt
                    static var one: Slot { Slot(raw: 1) }
                    static func < (l: Slot, r: Slot) -> Bool { l.raw < r.raw }
                    static func += (l: inout Slot, r: Slot) { precondition(l.raw < 9); l.raw &+= r.raw }
                }
                func below(_ end: Slot) { var s = Slot(raw: 0); while s < end { s += .one } }
                func most(_ end: Slot) { var t = Slot(raw: 0); while t <= end { t += .one } }
                func free(_ u: inout Slot) { u += .one }
                """
            )
            #expect(places == ["precondition precondition(l.raw < 9)", "call t += .one", "call u += .one"])
        }

        @Test func `a call that passes nothing is no place, and one that passes a value to a precondition is`() throws {
            let places = try Self.places(
                """
                struct Q {
                    var n = 1
                    init() { precondition(n > 1) }
                    init(_ k: Int) { precondition(k > 0); n = k }
                }
                func f() { _ = Q(); _ = Q(0) }
                func sum(_ a: String?) { _ = (a.map { $0.utf8.count + 1 } ?? 0) + 2 }
                func room(_ n: Int) { var a: [Int] = []; a.reserveCapacity(n) }
                """
            )
            #expect(places == ["precondition precondition(n > 1)", "precondition precondition(k > 0)", "call Q(0)"])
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
