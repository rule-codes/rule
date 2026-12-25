#if Command
    import Process
    import Rule
    import Rule_Reason
    import Testing

    @testable import Rule_Trap

    @Suite struct `Rule.Trap Tests` {
        static func module(_ source: Swift.String, over lower: Swift.String = "", named name: Swift.String = "t") throws -> Rule.Trap.Module {
            let script = """
                if [ -z "$SDKROOT" ] && command -v xcrun > /dev/null; then SDKROOT=$(xcrun --show-sdk-path) && export SDKROOT; fi
                directory=$(mktemp -d) && printf '%s' "$1" > "$directory/t.swift" && printf '%s' "$2" > "$directory/low.swift" &&
                (cd "$directory" && swiftc -emit-module -parse-as-library -module-name low low.swift) &&
                swiftc -frontend ${SDKROOT:+-sdk "$SDKROOT"} -dump-ast -dump-ast-format json -module-name "$3" -I "$directory" "$directory/t.swift"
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
            return .init(name: "t", own: true, files: [(path: "t.swift", tree: tree, text: source)])
        }

        static func places(_ source: Swift.String, reasons: [Rule.Reason] = []) throws -> [Swift.String] {
            let listing = try Rule.Trap.Listing.of([module(source)], reasons: reasons)
            return (listing.places + listing.undecided).sorted { ($0.line, $0.column, $0.kind.rawValue) < ($1.line, $1.column, $1.kind.rawValue) }
                .map { "\($0.kind.rawValue) \($0.code)" }
        }

        static func split(_ source: Swift.String) throws -> (findings: [Swift.String], undecided: [Swift.String]) {
            let listing = try Rule.Trap.Listing.of([module(source)])
            return (listing.places.map { "\($0.kind.rawValue) \($0.code)" }, listing.undecided.map { "\($0.kind.rawValue) \($0.code)" })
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
                "import low\npublic func g(_ a: [Int], _ i: Int) { _ = element(a, i) }\npublic func h(_ a: [Int], _ i: Int) { _ = through(a, i); _ = own(a) }\npublic func j(_ i: Int) { stated(i) }",
                over: source
            )
            let listing = Rule.Trap.Listing.of([.init(name: "low", own: false, files: low.files), user])
            #expect(listing.places.map(\.code) == ["element(a, i)", "through(a, i)", "stated(i)"])
            #expect(listing.undecided.map(\.code) == ["own(a)"])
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

        @Test func `a place is a finding when an argument reaches the trap, and undecided when a test or another value stands before it`() throws {
            let split = try Self.split(
                """
                public func f(_ a: Int, _ d: [Int], _ o: Int?, _ x: Any, _ g: () throws -> Void) {
                    _ = o!
                    _ = x as! Int
                    try! g()
                    _ = d[a]
                    precondition(d.count > 3)
                }
                public func h(_ a: Int, _ b: UInt64, _ c: Double) { _ = 0..<a; _ = UInt8(b); _ = Int(c) }
                public func e(_ a: Int) { if a == 3 { fatalError() } }
                public func u(_ a: Int, _ d: [Int]) -> Int {
                    let found = d.reduce(0, &+)
                    guard a.isMultiple(of: 2) else { return d[found] }
                    return d[a]
                }
                """
            )
            #expect(
                split.findings == [
                    "unwrap o!", "cast x as! Int", "try try! g()", "unseen g()", "index d[a]", "precondition precondition(d.count > 3)",
                    "range 0..<a", "conversion UInt8(b)", "conversion Int(c)", "fatal fatalError()",
                ]
            )
            #expect(split.undecided == ["index d[found]", "index d[a]"])
        }

        @Test func `a value a type keeps is free when its initializer takes it untested, and undecided when a test guards it`() throws {
            let split = try Self.split(
                """
                public struct Free { let n: Int; public init(_ n: Int) { self.n = n }; public func next() -> Int { n + 1 } }
                public struct Kept { let n: Int; public init?(_ n: Int) { guard n < 9 else { return nil }; self.n = n }; public func next() -> Int { n + 1 } }
                public struct Pile { private var items: [Int] = []; public mutating func pop() -> Int { items.removeLast() } }
                """
            )
            #expect(split.findings == ["arithmetic n + 1", "precondition items.removeLast()"])
            #expect(split.undecided == ["arithmetic n + 1"])
        }

        @Test func `a call is a finding when the caller hands on a free argument, and undecided when it hands on a value of its own`() throws {
            let split = try Self.split(
                """
                func checked(_ a: Int) { precondition(a > 0) }
                public func free(_ a: Int) { checked(a) }
                public func own(_ a: [Int]) { let n = a.reduce(0, &+); checked(n) }
                public func exact(_ a: UInt) { guard let n = Int(exactly: a) else { return }; _ = n; _ = Int(a) }
                public struct Header { var n: Int; init(n: Int) { self.n = n }; public func check() { precondition(n > 0) } }
                public func header(_ h: Header) { h.check() }
                public func sum(_ a: UInt, _ b: UInt) -> UInt { let r = a.addingReportingOverflow(b); precondition(!r.overflow); return r.partialValue }
                """
            )
            #expect(split.findings == ["precondition precondition(a > 0)", "call checked(a)", "precondition precondition(!r.overflow)"])
            #expect(split.undecided == ["call checked(n)", "conversion Int(a)", "precondition precondition(n > 0)", "call h.check()"])
        }

        @Test func `a requirement of a standard protocol on a generic value, and a loop over a generic sequence, are findings`() throws {
            let split = try Self.split(
                """
                func f<T: BinaryInteger>(_ v: T, _ n: T) -> T { v << n }
                func g<S: Sequence>(_ s: S) { for _ in s {} }
                func h<C: Collection>(_ c: C) -> Int { c.count }
                func i(_ a: [Int]) { for _ in a {} }
                func j(_ a: (some Equatable)?) { _ = a.map { _ in 1 } }
                """
            )
            #expect(split.findings == ["unseen v << n", "unseen s", "unseen c.count"])
            #expect(split.undecided == [])
        }

        @Test func `a number of splits, a character that may not be ASCII, a byte count and a wide number are places`() throws {
            let split = try Self.split(
                """
                public func f(_ s: String, _ n: Int, _ u: Unicode.Scalar, _ p: UnsafeRawPointer, _ w: UInt128, _ i: String.Index) {
                    _ = s.split(separator: " ", maxSplits: 1)
                    _ = s.split(separator: " ", maxSplits: n)
                    _ = UInt8(ascii: "a")
                    _ = UInt8(ascii: u)
                    _ = unsafe UnsafeRawBufferPointer(start: p, count: 4)
                    _ = Int128(w)
                    _ = s.distance(from: s.startIndex, to: s.endIndex)
                    _ = s.distance(from: s.startIndex, to: i)
                }
                public func g(_ p: UnsafeRawPointer, _ n: Int) { unsafe h(RawSpan(_unsafeStart: p, byteCount: n)) }
                public func h(_ s: borrowing RawSpan) {}
                """
            )
            #expect(
                split.findings == [
                    "precondition s.split(separator: \" \", maxSplits: n)", "precondition UInt8(ascii: u)", "conversion Int128(w)",
                    "index s.distance(from: s.startIndex, to: i)", "precondition RawSpan(_unsafeStart: p, byteCount: n)",
                ]
            )
            #expect(split.undecided == [])
        }

        @Test func `a local unowned reference is undecided`() throws {
            let split = try Self.split("final class K { func g() { unowned let me = self; _ = me } }")
            #expect(split.findings == [])
            #expect(split.undecided == ["unowned me"])
        }

        @Test func `a dependency's trap reached through a local, the receiver's state or a generic value is undecided, not left out`() throws {
            let source = """
                public struct Pile { var items: [Int] = []; public init(_ a: [Int]) { items = a + a }; public mutating func pop() -> Int { items.removeLast() } }
                public func element(_ a: [Int], _ i: Int) -> Int { a[i] }
                public func sum<T: Numeric>(_ a: T, _ b: T) -> T { a + b }
                """
            let low = try Self.module(source, named: "low")
            let user = try Self.module(
                """
                import low
                public func g(_ a: [Int]) { var pile = Pile(a); _ = pile.pop() }
                public func h(_ a: [Int]) { let place = a.reduce(0, &+); _ = element(a, place) }
                public func k(_ a: Int) { _ = sum(a, 1) }
                """,
                over: source
            )
            let listing = Rule.Trap.Listing.of([.init(name: "low", own: false, files: low.files), user])
            #expect(listing.places.map(\.code) == [])
            #expect(listing.undecided.map(\.code) == ["pile.pop()", "element(a, place)", "sum(a, 1)"])
        }

        @Test func `values at the ends of the widest integers are read without an overflow of the tool's own`() throws {
            let split = try Self.split(
                """
                public func f(_ a: Int128, _ n: Int128, _ u: UInt128) {
                    var up = a
                    var down = a
                    while up < n { up += 1; down -= 1 }
                    for i in a..<n { _ = i }
                    if n > Int128.max { _ = n }
                    if a < Int128.min { _ = a }
                    if a != Int128.max { _ = a }
                    _ = Int128(bitPattern: u)
                    _ = Int128(truncatingIfNeeded: a)
                    let most = Int128.max
                    if most != Int128.max { _ = most }
                }
                public func g(_ a: Int128) -> Int128 { -a }
                public func h(_ a: Int128) -> Int128 { abs(a) }
                public func i(_ a: Int128) -> Int128 { -(-a) }
                public func j(_ a: Int128) -> Int128 { a % Int128.min }
                """
            )
            #expect(split.findings == ["range a..<n", "arithmetic -a", "arithmetic abs(a)", "arithmetic -a"])
        }

        @Test func `an argument of an internal function is an input only where a caller hands on one it did not test`() throws {
            let split = try Self.split(
                """
                func bounded(_ a: Int) -> UInt { UInt(a) }
                public func loop() { for i in 0..<8 { _ = bounded(i) } }
                func tested(_ a: [Int]) -> Int { a[0] }
                public func guarded(_ a: [Int]) -> Int { guard a.count == 1 else { return 0 }; return tested(a) }
                package func handed(_ a: Int) -> UInt { UInt(a) }
                func between(_ a: Int) -> UInt { handed(a) }
                public func open(_ a: Int) -> UInt { between(a) }
                func unused(_ a: Int) -> UInt { UInt(a) }
                func ping(_ a: Int, _ x: Bool) -> UInt { if x { return pong(a, x) } else { return UInt(a) } }
                func pong(_ a: Int, _ x: Bool) -> UInt { ping(a, x) }
                """
            )
            #expect(split.findings == ["conversion UInt(a)"])
            #expect(split.undecided == ["conversion UInt(a)", "index a[0]", "conversion UInt(a)", "conversion UInt(a)"])
        }

        @Test func `a value a type keeps is an input of an internal method only where a caller did not test it`() throws {
            let split = try Self.split(
                """
                public struct S {
                    public var n: Int
                    public init(_ n: Int) { self.n = n }
                    func next() -> Int { n + 1 }
                    public func most() -> Int { guard n < 9 else { return 0 }; return next() }
                    func last() -> Int { n - 1 }
                    public func least() -> Int { last() }
                    var half: Int { n * 2 }
                    public var twice: Int { half }
                }
                """
            )
            #expect(split.findings == ["arithmetic n - 1", "arithmetic n * 2"])
            #expect(split.undecided == ["arithmetic n + 1"])
        }

        @Test func `a comparison of generic values inside an optional, a tuple or an array is a finding, and one with nil is not`() throws {
            let split = try Self.split(
                """
                public struct Box<Value: Comparable>: Equatable { public static func == (l: Self, r: Self) -> Bool { true } }
                public func f<T: Comparable, C: Collection>(_ a: T?, _ b: T, _ n: Int, _ d: [T], _ x: Box<T>?, _ c: C, _ e: C.Element?, _ o: Int?, _ p: UnsafePointer<T>)
                where C.Element: Equatable {
                    _ = a == b
                    _ = (b, n) < (b, n)
                    _ = d == d
                    _ = e != e
                    _ = a == nil
                    _ = x == x
                    _ = o == n
                    _ = p == p
                    _ = c.startIndex != c.endIndex
                    _ = (n, n) < (n, n)
                }
                """
            )
            #expect(split.findings == ["unseen a == b", "unseen (b, n) < (b, n)", "unseen d == d", "unseen e != e", "unseen c.startIndex", "unseen c.startIndex != c.endIndex", "unseen c.endIndex"])
            #expect(split.undecided == [])
        }

        @Test(arguments: [
            ("$sxSgD", true), ("$sx_SitD", true), ("$sSi_xtD", true), ("$sSayxGD", true), ("$ss10ArraySliceVyq_GD", true),
            ("$s7ElementSTQzSgD", true), ("$sSDySSqd__GSgD", true), ("$sSiSgD", false), ("$s3box3BoxVyxGSgD", false),
            ("$sSay3box3BoxVyxGGD", false), ("$s4text0A3BoxVyxG_SitD", false), ("$sSi_SitD", false), ("$sSS5IndexVSgD", false), ("Int", false),
            ("$s99999999999999999999999xSgD", true), ("$sSpyxGD", false), ("$sSRyxGSgD", false), ("$ss7KeyPathCyxSiGD", false),
        ]) func `the mangled name of a type says whether it holds a generic value`(_ type: Swift.String, _ holds: Swift.Bool) {
            #expect(Rule.Trap.Mangled.holdsGeneric(type) == holds)
        }

        static func agreed(_ place: Rule.Reason.Place, _ claim: Rule.Reason.Claim, reader: Swift.Int? = 2) throws -> [Rule.Reason] {
            [.init(place: place, claim: claim, text: "a is bounded", writer: try #require(.init(1)), reader: reader.flatMap(Rule.Reason.Job.init))]
        }

        @Test(arguments: [1, nil]) func `a place whose reason no other job read stays a finding`(_ reader: Swift.Int?) throws {
            let source = "public func f(_ a: Int) -> Int { a + 1 }"
            let place = try #require(try Rule.Trap.Listing.of([Self.module(source)]).places.first?.place)
            #expect(try Self.places(source, reasons: Self.agreed(place, .safe, reader: reader)) == ["arithmetic a + 1"])
        }

        @Test func `a recorded reason ends when the code under the place changes`() throws {
            let source = "public func f(_ a: Int) -> Int { a + 1 }"
            let listing = try Rule.Trap.Listing.of([Self.module(source)])
            let place = try #require(listing.places.first?.place)
            let reasons = try Self.agreed(place, .safe)
            #expect(try Self.places(source, reasons: reasons) == [])
            #expect(try Self.places("public func f(_ a: Int) -> Int { _ = a; return a + 1 }", reasons: reasons) == ["arithmetic a + 1"])
        }

        @Test func `a precondition a reason records reaches the callers, and the reason ends when the callee changes`() throws {
            let source = "func low(_ a: [Int]) -> Int { a[0] }\npublic func f(_ a: [Int]) -> Int { low(a) }"
            let place = try #require(try Rule.Trap.Listing.of([Self.module(source)]).places.first?.place)
            let reasons = try Self.agreed(place, .precondition)
            #expect(try Self.places(source, reasons: reasons) == ["index a[0]", "call low(a)"])
        }
    }
#endif
