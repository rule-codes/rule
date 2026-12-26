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
            return .init(name: "t", package: "t", own: true, files: [(path: "t.swift", tree: tree, text: source)])
        }

        static func places(_ source: Swift.String, reasons: [Rule.Reason] = []) throws -> [Swift.String] {
            let listing = try Rule.Trap.Listing.of([module(source)], reasons: ["t": reasons])
            return (listing.places + listing.undecided + listing.stated).sorted { ($0.line, $0.column, $0.kind.rawValue) < ($1.line, $1.column, $1.kind.rawValue) }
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

        @Test func `a call of a closure, a protocol requirement or an overridable method is no place by itself`() throws {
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
            #expect(places == [])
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
            let listing = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: false, files: low.files), user])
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
                    "unwrap o!", "cast x as! Int", "try try! g()", "index d[a]", "precondition precondition(d.count > 3)",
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
            #expect(split.undecided == ["call checked(n)", "precondition precondition(n > 0)", "call h.check()"])
        }

        @Test func `an estimate a caller's sequence gives can be negative, and the estimate of an array and a count cannot, however large the count`() throws {
            let split = try Self.split(
                """
                public func a<S: Sequence>(_ s: S) -> UInt { UInt(s.underestimatedCount) }
                public func b(_ s: AnySequence<Int>) -> UInt { UInt(s.underestimatedCount) }
                public func c<S: Sequence>(_ s: S) -> UInt { s.underestimatedCount < 0 ? 0 : UInt(s.underestimatedCount) }
                public func d(_ s: [Int]) -> UInt { UInt(s.underestimatedCount) }
                public func e<C: Collection>(_ c: C) -> UInt { UInt(c.count) }
                public func j<C: Collection>(_ c: C) -> Int { c.count + 1 }
                public func g<S: Sequence, T: Sequence>(_ s: S, _ t: T) -> Int { s.underestimatedCount + t.underestimatedCount }
                public func h<S: Sequence>(_ s: S) -> UInt { UInt(s.lazy.map { $0 }.underestimatedCount) }
                public func i(_ s: [Int]) -> UInt { UInt(s.lazy.map { $0 }.underestimatedCount) }
                extension Sequence { public func most() -> UInt { UInt(underestimatedCount) } }
                """
            )
            #expect(
                split.findings == [
                    "conversion UInt(s.underestimatedCount)", "conversion UInt(s.underestimatedCount)", "arithmetic s.underestimatedCount + t.underestimatedCount",
                    "conversion UInt(underestimatedCount)",
                ]
            )
            #expect(split.undecided == ["arithmetic c.count + 1", "conversion UInt(s.lazy.map { $0 }.underestimatedCount)"])
        }

        @Test func `the bit width of a caller's integer and the first index of a range have no bound of ours`() throws {
            let places = try Self.places(
                """
                public func a<T: FixedWidthInteger>(_ t: T) -> UInt8 { UInt8(T.bitWidth) }
                public func b<T: BinaryInteger>(_ t: T) -> UInt8 { UInt8(t.trailingZeroBitCount) }
                public func c(_ t: Int) -> UInt8 { UInt8(Int.bitWidth) & UInt8(t.trailingZeroBitCount) }
                public func d(_ r: Range<Int>) -> UInt { UInt(r.startIndex) }
                public func e(_ a: ArraySlice<Int>, _ b: UnsafeBufferPointer<Int>) -> UInt { UInt(a.startIndex) + UInt(b.startIndex) }
                public func g<C: Collection>(_ c: C) -> UInt where C.Index == Int { UInt(c.startIndex) }
                """
            )
            #expect(
                places == [
                    "conversion UInt8(T.bitWidth)", "conversion UInt8(t.trailingZeroBitCount)", "conversion UInt(r.startIndex)", "conversion UInt(c.startIndex)",
                ]
            )
        }

        @Test func `a total requirement on a generic value, and a loop over a generic sequence, are no places`() throws {
            let split = try Self.split(
                """
                func f<T: BinaryInteger>(_ v: T, _ n: T) -> T { v << n }
                func g<S: Sequence>(_ s: S) { for _ in s {} }
                func h<C: Collection>(_ c: C) -> Int { c.count }
                func i(_ a: [Int]) { for _ in a {} }
                func j(_ a: (some Equatable)?) { _ = a.map { _ in 1 } }
                """
            )
            #expect(split.findings == [])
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
            let listing = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: false, files: low.files), user])
            #expect(listing.places.map(\.code) == ["sum(a, 1)"])
            #expect(listing.undecided.map(\.code) == ["pile.pop()", "element(a, place)"])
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
            #expect(split.undecided == ["conversion UInt(a)", "conversion UInt(a)"])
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

        @Test func `a comparison of generic values, also inside an optional, a tuple or an array, is no place`() throws {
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
            #expect(split.findings == [])
            #expect(split.undecided == [])
        }

        @Test func `a closure or a conformance that traps is listed where it is written, and the call of it is not`() throws {
            let low = """
                public protocol Named { var name: String { get }; func at(_ i: Int) -> Int }
                public func run(_ f: (Int) -> Int, _ n: some Named) -> String { _ = f(3); return n.name }
                """
            let user = """
                import low
                public struct Loud: Named, CustomStringConvertible {
                    let a: [Int]
                    public init(_ a: [Int]) { self.a = a }
                    public var name: String { a.isEmpty ? "" : "\\(a.first!)\\(a[1])" }
                    public var description: String { "\\(a[0])" }
                    public func at(_ i: Int) -> Int { a[i] }
                }
                public func use(_ a: [Int]) -> String { run({ a[$0] }, Loud(a)) }
                """
            let below = try Self.module(low, named: "low")
            let alone = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: true, files: below.files)])
            #expect((alone.places + alone.undecided).isEmpty)
            let listing = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: false, files: below.files), try Self.module(user, over: low)])
            #expect((listing.places + listing.undecided).map(\.code).sorted() == ["a[$0]", "a[0]", "a[1]", "a[i]"])
        }

        @Test func `a generic function that hands over a bad value of its own is a finding, and one that hands on its argument is not`() throws {
            let split = try Self.split(
                """
                public func first<C: Collection>(_ c: C) -> C.Element { c[c.startIndex] }
                public func at<C: Collection>(_ c: C, _ i: C.Index) -> C.Element { c[i] }
                public func beyond<C: Collection>(_ c: C, _ i: C.Index) -> C.Element { c[c.index(after: i)] }
                public func plus<T: Numeric>(_ a: T, _ b: T) -> T { a + b }
                public func raised<T: Numeric>(_ a: T) -> T { a + 1 }
                public func total<T: Numeric>(_ a: [T]) -> T { a.reduce(.zero, +) }
                public func sum(_ a: Int) -> Int { plus(a, 1) }
                public func every<C: Collection>(_ c: C) -> [C.Element] {
                    var all: [C.Element] = []
                    var i = c.startIndex
                    while i < c.endIndex { all.append(c[i]); c.formIndex(after: &i) }
                    return all
                }
                public func narrow<T: BinaryInteger>(_ v: T) -> UInt8 { UInt8(v) }
                public func moved<C: MutableCollection>(_ c: inout C, _ i: UInt) where C.Index == Int {
                    guard let index = Int(exactly: i) else { return }
                    c.swapAt(index, index)
                }
                """
            )
            #expect(split.findings == ["index c[c.startIndex]", "arithmetic a + 1", "call plus(a, 1)", "conversion UInt8(v)"])
            #expect(split.undecided == ["index c[c.index(after: i)]", "arithmetic +", "index c.swapAt(index, index)"])
        }

        @Test func `a requirement of our own given a value of the caller's own is undecided where a conformance can trap on it`() throws {
            let split = try Self.split(
                """
                public protocol Store { associatedtype E; var count: Int { get }; func at(slot i: Int) -> E; func plain(_ i: Int) -> Int }
                public struct Box: Store {
                    let a: [Int]
                    public init(_ a: [Int]) { self.a = a }
                    public var count: Int { a.count }
                    public func at(slot i: Int) -> Int { a[i] }
                    public func plain(_ i: Int) -> Int { i &+ 1 }
                }
                public func past<S: Store>(_ s: S) -> S.E { s.at(slot: s.count) }
                public func same<S: Store>(_ s: S, _ i: Int) -> S.E { s.at(slot: i) }
                public func total<S: Store>(_ s: S) -> Int { s.plain(s.count) }
                """
            )
            #expect(split.findings == ["index a[i]"])
            #expect(split.undecided == ["call s.at(slot: s.count)"])
        }

        static let scanner = """
            public struct Scan {
                @usableFromInline var offset = 0
                let source: [UInt8]
                public init(_ source: [UInt8]) { self.source = source }
                var isAtEnd: Bool { offset == source.count }
                public func peek() -> UInt8? { isAtEnd ? nil : source[offset] }
                public mutating func advance() { precondition(offset < source.count); offset += 1 }
                public var position: UInt { UInt(offset) }
            }

            """

        @Test func `a step of a scanner is safe right after it showed an element, and undecided after a change`() throws {
            let split = try Self.split(
                Self.scanner + """
                    public func one(_ s: inout Scan) { while let b = s.peek() { _ = b; s.advance() } }
                    public func other(_ s: inout Scan) { while s.peek() != nil { s.advance() } }
                    public func past(_ s: inout Scan) { while let b = s.peek() { guard b < 128 else { s.advance(); continue }; s.advance() } }
                    public func stays(_ s: inout Scan) { if let b = s.peek() { if b > 9 { s.advance() }; s.advance(/* if */) } }
                    public func two(_ s: inout Scan) { while let b = s.peek() { _ = b; s.advance(); s.advance( ) } }
                    public func given(_ s: inout Scan, _ f: (inout Scan) -> Void) { if let b = s.peek() { _ = b; f(&s); s.advance(/* f */) } }
                    public func set(_ s: inout Scan, _ o: Scan) { if let b = s.peek() { _ = b; s = o; s.advance(/* o */) } }
                    public func kept(_ s: inout Scan) { if let b = s.peek() { _ = b; let g = { s.advance(/* g */) }; g(); g() } }
                    """
            )
            #expect(split.findings == ["precondition precondition(offset < source.count)"])
            #expect(split.undecided == ["call s.advance(/* if */)", "call s.advance( )", "call s.advance(/* f */)", "call s.advance(/* o */)", "call s.advance(/* g */)"])
        }

        @Test func `what a call shows holds only where the call ran to its end`() throws {
            let places = try Self.places(
                """
                enum Refused: Error { case one }
                func checked(_ a: [Int], _ i: Int) throws -> Int { guard i >= 0, i < a.count else { throw Refused.one }; return 1 }
                struct Asked { func sure(_ a: [Int], _ i: Int) -> Int { precondition(i >= 0 && i < a.count); return 1 } }
                public func done(_ a: [Int], _ i: Int) throws -> Int { _ = try checked(a, i); return a[i] }
                public func dropped(_ a: [Int], _ i: Int) -> Int { _ = try? checked(a, i); return a[ i] }
                public func caught(_ a: [Int], _ i: Int) -> Int { do { _ = try checked(a, i) } catch {}; return a[i ] }
                public func left(_ a: [Int], _ i: Int) -> Int { do { _ = try checked(a, i) } catch { return 0 }; return a[i] }
                func chained(_ q: Asked?, _ a: [Int], _ i: Int) -> Int { _ = q?.sure(a, i); return a[ i ] }
                public func taken(_ a: [Int]) -> Int { var b = a; guard b.count > 1 else { return 0 }; let c = b.removeLast(); return c + b[1] }
                """
            )
            #expect(places.filter { $0.hasPrefix("index") } == ["index a[ i]", "index a[i ]", "index a[ i ]", "index b[1]"])
        }

        @Test func `a method that moves on when it returns, and one a subclass can override, show nothing of the state after`() throws {
            let places = try Self.places(
                """
                public struct Walk {
                    var at = 0
                    let all: [Int]
                    public init(_ all: [Int]) { self.all = all }
                    mutating func step() -> Bool { defer { at += 1 }; return at < all.count }
                    public mutating func next() -> Int { step() ? all[at] : 0 }
                }
                open class Guarded {
                    public init() {}
                    open func fits(_ a: [Int], _ i: Int) -> Bool { i >= 0 && i < a.count }
                    public final func sure(_ a: [Int], _ i: Int) -> Bool { i >= 0 && i < a.count }
                }
                public func open(_ g: Guarded, _ a: [Int], _ i: Int) -> Int { g.fits(a, i) ? a[ i] : 0 }
                public func final(_ g: Guarded, _ a: [Int], _ i: Int) -> Int { g.sure(a, i) ? a[i] : 0 }
                """
            )
            #expect(places == ["index all[at]", "index a[ i]"])
        }

        @Test func `a position that one of its own writes can take out of bounds stays a place`() throws {
            let back = Self.scanner.replacing("offset += 1 }", with: "offset += 1 }\n    public mutating func back() { offset -= 1 }")
            #expect(try Self.places(back).filter { $0.contains("[offset]") || $0.contains("UInt(offset)") } == ["index source[offset]", "conversion UInt(offset)"])
            let shorter = Self.scanner.replacing("let source", with: "var source").replacing("offset += 1 }", with: "offset += 1 }\n    public mutating func cut() { source = [] }")
            #expect(try Self.split(shorter).undecided == ["index source[offset]"])
            let open = Self.scanner.replacing("@usableFromInline var offset", with: "public var offset")
            #expect(try Self.split(open).undecided.contains("index source[offset]"))
            let elsewhere = Self.scanner + "func move(_ s: inout Scan, _ n: Int) { s.offset = n }"
            #expect(try Self.places(elsewhere).filter { $0.contains("[offset]") || $0.contains("UInt(offset)") } == ["index source[offset]", "conversion UInt(offset)"])
        }

        @Test func `an internal function is judged by the values its callers hand on, and not where a caller may be unseen`() throws {
            let places = try Self.places(
                """
                func seen(_ a: Int) -> UInt { UInt(a) }
                public func loop() { for i in 0..<8 { _ = seen(i) }; _ = seen(3) }
                func both(_ a: Int) -> Int8 { Int8(a) }
                public func small() { _ = both(3); _ = both(300) }
                func passed(_ a: Int) -> UInt { UInt( a) }
                public func map(_ x: [Int]) -> [UInt] { _ = passed(3); return x.map(passed) }
                package func shared(_ a: Int) -> UInt { UInt(a ) }
                public func share() { _ = shared(3) }
                struct Mark: Hashable { let n: Int; func hash(into h: inout Hasher) { h.combine(UInt(n)) } }
                """
            )
            #expect(places == ["conversion Int8(a)", "conversion UInt( a)", "conversion UInt(a )", "conversion UInt(n)"])
        }

        @Test func `a value followed through a conversion of ours is a finding where the caller hands it on`() throws {
            let split = try Self.split(
                """
                public struct Place { public let raw: UInt; public init(_ raw: UInt) { self.raw = raw } }
                extension Int { public init?(exactly p: Place) { guard p.raw <= UInt(Self.max) else { return nil }; self = Int(p.raw) } }
                public func at(_ a: [Int], _ p: Place) -> Int {
                    guard let index = Int(exactly: p) else { preconditionFailure() }
                    return a[index]
                }
                public func make(_ p: Place) -> [UInt] {
                    guard let n = Int(exactly: p) else { return [] }
                    return (0..<n).map { UInt($0) }
                }
                """
            )
            #expect(split.findings == ["precondition preconditionFailure()", "index a[index]"])
            #expect(split.undecided == [])
        }

        @Test func `a pointer step, a cast between words and a duration of 64 bits are no places, and what the library checks is`() throws {
            let split = try Self.split(
                """
                public func f(_ p: UnsafeMutablePointer<Int>, _ q: UnsafePointer<Int>, _ n: Int, _ s: Int64, _ w: Int128, _ a: [Int], _ r: Range<Int>) {
                    _ = p.advanced(by: n)
                    _ = p.move()
                    p.initialize(to: 1)
                    p.deinitialize(count: 1)
                    p.deinitialize(count: n)
                    p.update(from: q, count: 3)
                    _ = unsafeBitCast(n, to: UInt.self)
                    _ = Duration.seconds(s) + .nanoseconds(s)
                    _ = Duration.seconds(w)
                    _ = a.index(after: n)
                    _ = a.span.extracting(r)
                    _ = UnsafeMutablePointer<Int>.allocate(capacity: n)
                }
                public func g(_ a: Duration, _ b: Duration) -> Duration { a + b }
                """
            )
            #expect(
                split.findings == [
                    "precondition p.deinitialize(count: n)", "precondition p.update(from: q, count: 3)", "arithmetic Duration.seconds(w)",
                    "arithmetic a.index(after: n)", "index a.span.extracting(r)", "precondition UnsafeMutablePointer<Int>.allocate(capacity: n)",
                    "arithmetic a + b",
                ]
            )
            #expect(split.undecided == [])
        }

        @Test func `a value put in an output span is no place where the span is seen not to be full`() throws {
            let split = try Self.split(
                """
                public func f(_ output: inout OutputSpan<Int>, _ a: [Int]) {
                    var rest = a[...]
                    while !output.isFull, let one = rest.popFirst() { output.append(one) }
                    output.append(3)
                    if !output.isFull { output.append(4); output.append(5) }
                }
                """
            )
            #expect(split.findings + split.undecided == ["precondition output.append(3)", "precondition output.append(5)"])
        }

        @Test func `a range that contains a value bounds it, and a fixed array knows its size`() throws {
            let split = try Self.split(
                """
                public func f(_ n: Int, _ a: InlineArray<4, Int>) -> Int {
                    guard (0..<9).contains(n) else { fatalError() }
                    _ = UInt8(n)
                    _ = a[3]
                    _ = a[n & 3]
                    return a[n]
                }
                """
            )
            #expect(split.findings == ["fatal fatalError()"])
            #expect(split.undecided == ["index a[n]"])
        }

        static func across(_ low: Swift.String, _ user: Swift.String) throws -> (findings: [Swift.String], undecided: [Swift.String]) {
            let below = try Self.module(low, named: "low")
            let listing = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: false, files: below.files), try Self.module("import low\n\(user)", over: low)])
            return (listing.places.map(\.code), listing.undecided.map(\.code))
        }

        @Test func `a call that reaches a division through many others is a finding only where the caller hands over the divisor`() throws {
            let steps = (1...20).map { "public func step\($0)(_ a: Int, _ b: Int) -> Int { step\($0 - 1)(a, b) }" }
            let low = """
                public func split<Value: BinaryInteger>(_ a: Value, by b: Value) -> Value { a.quotientAndRemainder(dividingBy: b).quotient }
                public func step0(_ a: Int, _ b: Int) -> Int { split(a, by: b) }
                \(steps.joined(separator: "\n"))
                public func days(_ a: Int) -> Int { step20(a, 86400) }
                """
            let user = """
                public func f(_ b: Int) -> Int { step20(100, b) }
                public func g(_ a: [Int]) -> Int { days(a.reduce(0, &+)) }
                """
            let listed = try Self.across(low, user)
            #expect(listed.findings == ["step20(100, b)"])
            #expect(listed.undecided == [])
        }

        static let calendar = """
            public struct Moment {
                public let seconds: Int
                public init(raw seconds: Int) { self.seconds = seconds }
                public init(_ seconds: some BinaryInteger) { self.init(raw: Int(seconds)) }
                public func adding(_ more: some BinaryInteger) -> Moment { Moment(seconds + Int(more)) }
            }
            public struct Stamp {
                public let moment: Moment
                init(kept moment: Moment) { self.moment = moment }
                public init?(_ moment: Moment) {
                    guard (0..<9999).contains(moment.seconds) else { return nil }
                    self.init(kept: moment)
                }
                public init?(after moment: Moment) {
                    guard Stamp(moment) != nil else { return nil }
                    self.init(kept: Moment(moment.seconds + 1))
                }
                public var text: String { Moment(Int(moment.seconds) - 1).seconds.description }
            }

            """

        @Test func `a date of four parsed digits handed to another package is no finding, and a free one is`() throws {
            let split = try Self.across(
                Self.calendar + "public func digits(_ a: ArraySlice<UInt8>) -> Int { a.prefix(4).reduce(0) { $0 &* 10 &+ Int($1) } }",
                """
                public func parsed(_ a: ArraySlice<UInt8>) -> Stamp? { let moment = Moment(digits(a)); return Stamp(after: moment) }
                public func added(_ m: Moment, _ n: Int) -> Moment { m.adding(n) }
                """
            )
            #expect(split.findings == ["m.adding(n)"])
            #expect(!split.undecided.contains("Moment(digits(a))"))
        }

        @Test func `a value whose every public initializer bounds it is no finding where another package writes it`() throws {
            let split = try Self.across(
                Self.calendar,
                """
                public enum Value { case stamp(Stamp), plain(Int) }
                public func write(_ v: Value) -> String {
                    switch v {
                    case .stamp(let stamp): stamp.text
                    case .plain(let n): n.description
                    }
                }
                """
            )
            #expect(split.findings == [])
        }

        @Test func `one second more on a moment the function made is no finding, and on any moment it is`() throws {
            let split = try Self.across(
                Self.calendar,
                """
                public func leap(_ a: [Int]) -> Moment { let made = Moment(a.reduce(0, &+)); return made.adding(1) }
                public func any(_ m: Moment) -> Moment { m.adding(1) }
                """
            )
            #expect(split.findings == ["m.adding(1)"])
            #expect(split.undecided == ["made.adding(1)"])
        }

        @Test func `a default argument is a value of the callee's own, and a call that names it is judged by what it names`() throws {
            let split = try Self.across(
                """
                public func wait(_ a: [Int], delay: Duration = .milliseconds(250), tries: Int = 3) -> Duration { precondition(tries > 0); return delay * tries }
                public func twice(_ delay: Duration = .milliseconds(250)) -> Duration { delay + .seconds(1) }
                """,
                """
                public func quiet(_ a: [Int]) { _ = wait(a, delay: .seconds(1)); _ = twice(); _ = wait(a) }
                public func named(_ a: [Int], _ n: Int, _ d: Duration) { _ = wait(a, delay: .seconds(1), tries: n); _ = wait(a, tries: 0); _ = twice(d) }
                """
            )
            #expect(split.findings == ["wait(a, delay: .seconds(1), tries: n)", "wait(a, tries: 0)", "twice(d)"])
            #expect(split.undecided == [])
        }

        @Test func `a call into another package is judged by the constants, the bounds and the types handed over`() throws {
            let split = try Self.across(
                """
                public func byte(_ v: some BinaryInteger) -> UInt8 { UInt8(v) }
                public func deep(_ v: some BinaryInteger) -> UInt8 { byte(v) }
                public func sum<T: Numeric>(_ a: T, _ b: T) -> T { a + b }
                public func at(_ a: [Int], _ i: Int) -> Int { a[i] }
                public func power(_ n: Int) -> Int { precondition(n > 0 && (n & (n - 1)) == 0); return n }
                public func loop(_ n: Int, _ x: Bool) -> Int { x ? loop(n, !x) : at([1], n) }
                """,
                """
                public func fixed(_ u: UInt8) { _ = byte(200); _ = byte(300); _ = byte(u); _ = deep(u); _ = sum(1, 2); _ = power(4); _ = power(3) }
                public func bounded(_ a: [Int], _ n: Int) { if n >= 0, n < 200 { _ = deep(n + 1) }; if n >= 0, n < a.count { _ = at(a, n) } }
                public func free(_ n: Int) { _ = deep(n) }
                public func more(_ n: Int) { _ = sum(n, 2) }
                public func inside(_ a: [Int], _ n: Int) { _ = at(a, n) }
                public func round(_ n: Int) { _ = loop(n, true) }
                """
            )
            #expect(split.findings == ["byte(300)", "power(3)", "deep(n)", "sum(n, 2)", "at(a, n)", "loop(n, true)"])
            #expect(split.undecided == [])
        }

        @Test func `a bound the caller tested does not outlive a change, a shadow or a closure's own parameter in the callee`() throws {
            let split = try Self.across(
                """
                public func step(_ a: [Int], _ i: inout Int) -> Int { i += 5; return a[i] }
                public func later(_ a: [Int], _ i: Int) -> Int { var i = i; i += 1; return a[i] }
                public func each(_ a: [Int], _ i: Int) -> Int { a.reduce(0) { _, i in a[i] } }
                public func other(_ a: [Int], _ i: Int, _ b: [Int]) -> Int { let a = b; return a[i] }
                public func mixed(_ i: Int, _ a: [Int], _ b: [Int]) -> Int { a[i] &+ b[i] }
                public func again(_ a: [Int], _ i: Int) -> Int { i == 0 ? a[0] : again(a, i - 1) &+ a[i + 1] }
                public func same(_ a: [Int], _ i: Int) -> Int { a[i] }
                """,
                """
                public func f(_ a: [Int], _ b: [Int], _ i: Int) {
                    guard i >= 0, i < a.count else { return }
                    _ = same(a, i)
                    _ = later(a, i)
                    _ = each(a, i)
                    _ = other(a, i, b)
                    _ = mixed(i, a, b)
                    _ = mixed(i, a, a)
                    _ = again(a, i)
                    var j = i
                    _ = step(a, &j)
                    _ = same(a, j)
                }
                """
            )
            #expect((split.findings + split.undecided).sorted() == ["again(a, i)", "each(a, i)", "later(a, i)", "mixed(i, a, b)", "other(a, i, b)", "same(a, j)", "step(a, &j)"])
        }

        @Test func `a parameter of a closure or an inner function has none of the bounds of a value of the same name`() throws {
            let places = try Self.places(
                """
                public func f(_ a: [Int], _ i: Int, _ b: [Int]) {
                    guard i >= 0, i < a.count else { return }
                    _ = a[i]
                    _ = b.map { i in a[i ] }
                    func inner(_ i: Int) -> Int { a[ i] }
                    let kept = { (i: Int) in a[ i ] }
                    _ = inner(9) &+ kept(9)
                }
                public func g(_ s: String) -> Substring? { let mark = s.firstIndex(of: "?"); return mark.map { at in s[s.index(after: at)...] } }
                """
            )
            #expect(places == ["index a[i ]", "index a[ i]", "index a[ i ]"])
        }

        @Test func `a call a conformance of the type handed over can trap in is not called safe`() throws {
            let split = try Self.across(
                "public protocol Place { func at(_ i: Int) -> Int }\npublic func first<P: Place>(_ p: P) -> Int { p.at(3) }",
                """
                public struct Row: Place { let a: [Int]; public init(_ a: [Int]) { self.a = a }; public func at(_ i: Int) -> Int { a[i] } }
                public struct Flat: Place { public init() {}; public func at(_ i: Int) -> Int { i } }
                public func f(_ a: [Int]) { _ = first(Row(a)); _ = first(Flat()) }
                """
            )
            #expect(split.findings == ["a[i]"])
        }

        @Test func `a capacity handed on through a conversion of another package reaches the precondition`() throws {
            let split = try Self.across(
                """
                public struct Count { public let raw: UInt; public init(_ raw: UInt) { self.raw = raw } }
                extension Int { public init(bits c: Count) { self = Int(bitPattern: c.raw) } }
                """,
                """
                final class Ring { init(capacity: Int) { precondition(capacity > 0 && (capacity & (capacity - 1)) == 0) } }
                public struct Queue { let ring: Ring; public init(capacity: Count) { ring = Ring(capacity: Int(bits: capacity)) } }
                """
            )
            #expect(split.findings == ["precondition(capacity > 0 && (capacity & (capacity - 1)) == 0)", "Ring(capacity: Int(bits: capacity))"])
            #expect(split.undecided == [])
        }

        @Test(arguments: [
            ("OutputSpan<Int>", "withUnsafeMutableBufferPointer", "UnsafeMutableBufferPointer<Int>"),
            ("OutputRawSpan", "withUnsafeMutableBytes", "UnsafeMutableRawBufferPointer"),
        ])
        func `a count the library checks when a closure returns is a place where it is written`(_ span: Swift.String, _ name: Swift.String, _ buffer: Swift.String) throws {
            let split = try Self.split(
                """
                public func edit(_ o: inout \(span), _ body: (\(buffer), inout Int) throws -> Void) rethrows {
                    var (all, count) = o.\(name) { all, count in (all, count) }
                    defer {
                        let final = count
                        o.\(name) { _, kept in kept = final }
                    }
                    try body(all, &count)
                }
                public func good(_ o: inout \(span), _ n: Int) {
                    o.\(name) { _, kept in kept = 0 }
                    o.\(name) { b, kept in kept = b.count }
                    o.\(name) { b, kept in if n >= 0, n <= b.count { kept = n } }
                    o.\(name) { b, kept in if kept < b.count { kept += 1 } }
                }
                public func bad(_ o: inout \(span), _ n: Int, _ body: (inout Int) -> Void) {
                    o.\(name) { _, kept in kept = n }
                    o.\(name) { _, kept in kept += 1 }
                    o.\(name) { _, kept in body(&kept) }
                }
                public func whole(_ o: inout \(span), _ body: (\(buffer), inout Int) -> Void) { o.\(name)(body) }
                """
            )
            #expect(split.findings == ["precondition kept = final", "precondition kept = n", "precondition body(&kept)", "precondition o.\(name)(body)"])
            #expect(split.undecided == ["precondition kept += 1"])
        }

        @Test func `a buffer a closure must keep, and a fixed array a closure must fill, are places`() throws {
            let split = try Self.split(
                """
                public func f(_ a: inout [Int], _ body: (inout UnsafeMutableBufferPointer<Int>) -> Void, _ fill: (inout OutputSpan<Int>) -> Void) {
                    a.withUnsafeMutableBufferPointer { b in b.sort(); if !b.isEmpty { b[0] = 1 } }
                    a.withUnsafeMutableBufferPointer { b in b = .init(start: nil, count: 0) }
                    a.withUnsafeMutableBufferPointer { b in body(&b) }
                    a.withUnsafeMutableBufferPointer(body)
                    _ = InlineArray<3, Int>(initializingWith: fill)
                    _ = InlineArray<3, Int>(initializingWith: { $0.append(1) })
                }
                """
            )
            #expect(
                split.findings.filter { $0.hasPrefix("precondition") } == [
                    "precondition body(&b)", "precondition a.withUnsafeMutableBufferPointer(body)", "precondition InlineArray<3, Int>(initializingWith: fill)",
                ]
            )
            #expect(split.undecided.contains("precondition b = .init(start: nil, count: 0)"))
            #expect(split.undecided.contains("precondition InlineArray<3, Int>(initializingWith: { $0.append(1) })"))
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

        static let chain = (
            low: "public func low(_ a: [Int]) -> Int { a[0] }\npublic func calm(_ a: Int) -> Int { a }\npublic func both(_ a: [Int]) -> Int { calm(low(a)) }",
            user: "public func f(_ a: [Int]) -> Int { both(a) }"
        )

        static func stacked(_ low: Swift.String, _ user: Swift.String, reasons: [Swift.String: [Rule.Reason]] = [:]) throws -> Rule.Trap.Listing {
            let below = try Self.module(low, named: "low")
            return Rule.Trap.Listing.of(
                [.init(name: "low", package: "low", own: false, files: below.files), try Self.module("import low\n\(user)", over: low)],
                reasons: reasons
            )
        }

        static func lowest(_ low: Swift.String) throws -> Rule.Reason.Place {
            let below = try Self.module(low, named: "low")
            return try #require(Rule.Trap.Listing.of([.init(name: "low", package: "low", own: true, files: below.files)]).places.first?.place)
        }

        @Test func `a call names the place below where the trap is written`() throws {
            let call = try #require(try Self.stacked(Self.chain.low, Self.chain.user).places.first)
            #expect(call.code == "both(a)")
            let place = try Self.lowest(Self.chain.low)
            #expect(call.causes == [.init(package: "low", file: "t.swift", line: 1, column: 38, place: place)])
        }

        @Test func `an undecided call names the place below`() throws {
            let listing = try Self.stacked(
                "public struct Low { var all: [Int] = []; public init() {}; public func first() -> Int { all[0] } }",
                "public func f() -> Int { Low().first() }"
            )
            #expect(listing.undecided.map(\.code) == ["Low().first()"])
            #expect(listing.undecided.first?.causes.map(\.place.name) == ["t.swift first index"])
        }

        @Test func `a reason of a package below that counts as safe takes the calls that reach it off every list`() throws {
            let place = try Self.lowest(Self.chain.low)
            let listing = try Self.stacked(Self.chain.low, Self.chain.user, reasons: ["low": Self.agreed(place, .safe)])
            #expect(listing.all.isEmpty)
            #expect(listing.below == 1)
        }

        @Test func `a reason that counts as safe takes the calls in its own package off the list too`() throws {
            let source = "func low(_ a: [Int]) -> Int { precondition(a.count > 3); return 1 }\npublic func f(_ a: [Int]) -> Int { low(a) }"
            let place = try #require(try Rule.Trap.Listing.of([Self.module(source)]).places.first { $0.kind == .precondition }?.place)
            #expect(try Self.places(source).contains("call low(a)"))
            let listing = try Rule.Trap.Listing.of([Self.module(source)], reasons: ["t": Self.agreed(place, .safe)])
            #expect(listing.places + listing.undecided + listing.waiting + listing.stated == [])
            #expect(listing.harmless.map(\.code) == ["precondition(a.count > 3)"])
        }

        @Test func `a crash below without a reason that counts is still listed in the caller`() throws {
            let low =
                "public func low(_ a: [Int]) -> Int { a[0] }\npublic func more(_ a: [Int]) -> Int { precondition(a.count > 3); return 1 }\npublic func both(_ a: [Int]) -> Int { more(a) &+ low(a) }"
            let place = try Self.lowest(low)
            for claim in [Rule.Reason.Claim.safe, .precondition] {
                for reader in [2, 1, nil] {
                    let listing = try Self.stacked(low, Self.chain.user, reasons: ["low": Self.agreed(place, claim, reader: reader)])
                    #expect(listing.places.map(\.code) == ["both(a)"])
                    #expect(listing.waiting == [])
                }
            }
        }

        @Test func `a reason of a package below whose code changed takes no call off the list`() throws {
            let place = try Self.lowest(Self.chain.low)
            let changed = Self.chain.low.replacing("a[0]", with: "a[1]")
            #expect(try Self.stacked(changed, Self.chain.user, reasons: ["low": Self.agreed(place, .safe)]).places.map(\.code) == ["both(a)"])
            #expect(try Self.stacked(Self.chain.low, Self.chain.user, reasons: ["other": Self.agreed(place, .safe)]).places.map(\.code) == ["both(a)"])
        }

        @Test(arguments: [1, nil], [Rule.Reason.Claim.safe, .precondition])
        func `a call whose only cause below has a reason no other job read waits for that place`(_ reader: Swift.Int?, _ claim: Rule.Reason.Claim) throws {
            let place = try Self.lowest(Self.chain.low)
            let listing = try Self.stacked(Self.chain.low, Self.chain.user, reasons: ["low": Self.agreed(place, claim, reader: reader)])
            #expect(listing.places + listing.undecided == [])
            #expect(listing.waiting.map(\.code) == ["both(a)"])
            #expect(listing.waiting.first?.causes == [.init(package: "low", file: "t.swift", line: 1, column: 38, place: place)])
            #expect(listing.below == 0)
        }

        @Test func `a call that waits for a call below names that call`() throws {
            let low = "func deep(_ a: [Int]) -> Int { precondition(a.count > 3); return 1 }\npublic func both(_ a: [Int]) -> Int { deep(a) }"
            let below = try Self.module(low, named: "low")
            let listed = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: true, files: below.files)])
            let call = try #require(listed.places.first { $0.kind == .call })
            let listing = try Self.stacked(low, Self.chain.user, reasons: ["low": Self.agreed(call.place, .safe, reader: nil)])
            #expect(listing.waiting.map(\.code) == ["both(a)"])
            #expect(listing.waiting.first?.causes.map(\.place) == [call.place])
        }

        @Test func `a place with a counting precondition is stated, and a caller still carries it`() throws {
            let place = try Self.lowest(Self.chain.low)
            let reasons = try Self.agreed(place, .precondition)
            let below = try Self.module(Self.chain.low, named: "low")
            let alone = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: true, files: below.files)], reasons: ["low": reasons])
            #expect(alone.stated.map(\.code) == ["a[0]"])
            #expect(alone.places.map(\.code) == ["low(a)"])
            #expect(try Self.stacked(Self.chain.low, Self.chain.user, reasons: ["low": reasons]).places.map(\.code) == ["both(a)"])
        }

        @Test func `a call that is shown to keep a stated condition of a package below is no place`() throws {
            let low = "public func low(_ n: Int) -> Int { precondition(n > 3); return n }"
            let reasons = ["low": try Self.agreed(try Self.lowest(low), .precondition)]
            let listing = try Self.stacked(low, "public func f(_ n: Int) -> Int { low(4) &+ low( n) }", reasons: reasons)
            #expect(listing.all.map(\.code) == ["low( n)"])
            #expect(listing.below == 1)
        }

        @Test func `the digest of a call stays when only a harmless part below changed, and ends when a part that can trap did`() throws {
            func digest(_ low: Swift.String, _ reasons: [Rule.Reason] = []) throws -> Rule.Reason.Digest? {
                try Self.stacked(low, Self.chain.user, reasons: ["low": reasons]).places.first?.place.digest
            }
            let first = try #require(try digest(Self.chain.low))
            #expect(try digest(Self.chain.low.replacing("-> Int { a }", with: "-> Int { a &+ 1 }")) == first)
            #expect(try digest(Self.chain.low.replacing("-> Int { a }", with: "-> Int { a + 1 }")) != first)
            #expect(try digest(Self.chain.low.replacing("a[0]", with: "a[1]")) != first)
        }

        @Test func `the digest of a call stays when a place below with a reason of its own is changed and read again`() throws {
            let low =
                "public func low(_ a: [Int]) -> Int { a[0] }\npublic func more(_ a: [Int]) -> Int { precondition(a.count > 3); return 1 }\npublic func both(_ a: [Int]) -> Int { more(a) &+ low(a) }"
            let changed = low.replacing("a[0]", with: "a[2]")
            func digest(_ low: Swift.String, _ reader: Swift.Int?) throws -> Rule.Reason.Digest? {
                try Self.stacked(low, Self.chain.user, reasons: ["low": Self.agreed(try Self.lowest(low), .safe, reader: reader)]).places.first?.place.digest
            }
            let first = try #require(try digest(low, nil))
            #expect(try digest(low, 2) == first)
            #expect(try digest(changed, 2) == first)
        }

        @Test func `the digest of a place is the same in its own package and in one above it that also holds other conformances`() throws {
            let low =
                "public protocol Row { func at(_ i: Int) -> Int }\npublic func first(_ r: some Row, _ i: Int) -> Int { r.at(i &+ 1) &+ r.at(3) }\npublic struct Low: Row { let a: [Int]; public func at(_ i: Int) -> Int { a[i] } }"
            let below = try Self.module(low, named: "low")
            let beside = try Self.module("import low\npublic struct Loud: Row { let a: [Int]; public func at(_ i: Int) -> Int { a[i &+ 1] } }", over: low, named: "beside")
            let user = try Self.module("import low\npublic func f(_ a: Low) -> Int { first(a, 4) }", over: low)
            let listed = Rule.Trap.Listing.of([.init(name: "low", package: "low", own: true, files: below.files)])
            let reasons = try (listed.places + listed.undecided).filter { $0.kind == .call }.flatMap { try Self.agreed($0.place, .safe) }
            #expect(reasons.count == 2)
            let listing = Rule.Trap.Listing.of(
                [
                    .init(name: "low", package: "low", own: false, files: below.files), .init(name: "beside", package: "beside", own: false, files: beside.files),
                    user,
                ],
                reasons: ["low": reasons]
            )
            #expect(listing.below == 2)
        }

        @Test func `code a macro writes is no place at a position of the file, and the argument it was given is`() throws {
            let source = "import Testing\npublic func f(_ a: [Int]) {\n    #expect(a[0] == 1)\n}"
            #expect(try Self.places(source) == ["index a[0]"])
        }
    }
#endif
