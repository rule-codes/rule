#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unsafe pointer in public signature`: Self {
            Self(
                "unsafe pointer in public signature",
                statement: "a public declaration names no `Unsafe…Pointer` in its signature, closures it takes included.",
                reason: "Give a `Span`, `MutableSpan`, `RawSpan` or `MutableRawSpan` instead. Where a pointer is the point "
                    + "of the declaration, mark it `@unsafe`: the caller then states `unsafe` at each use. Not reported: "
                    + "`@unsafe` and `@_spi` declarations and the members of an extension of an `Unsafe…Pointer` type.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the signature of a public declaration under `Sources/` that names an `Unsafe…Pointer`; bodies, "
                        + "`@unsafe`, `@_spi` and extensions of pointer types are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "closure parameter",
                        at: "Sources/Memory Core/Buffer.swift",
                        "extension Buffer {\n    public func withBytes<R>(_ body: (UnsafeRawBufferPointer) -> R) -> R { fatalError() }\n}"
                    ),
                    .breach(
                        "property and initializer",
                        at: "Sources/Memory Core/Buffer.swift",
                        count: 2,
                        "public struct Buffer {\n    public init(start: UnsafeMutablePointer<UInt8>) {}\n"
                            + "    public var base: Swift.UnsafeRawPointer? { nil }\n}"
                    ),
                    .passes(
                        "span",
                        at: "Sources/Memory Core/Buffer.swift",
                        "public struct Buffer {\n    public var bytes: RawSpan { fatalError() }\n"
                            + "    func withBytes<R>(_ body: (UnsafeRawBufferPointer) -> R) -> R { fatalError() }\n"
                            + "    private let base: UnsafeRawPointer\n}"
                    ),
                    .passes(
                        "body",
                        at: "Sources/Memory Core/Sum.swift",
                        "public func sum(_ values: [Int]) -> Int {\n"
                            + "    values.withUnsafeBufferPointer { (pointer: UnsafeBufferPointer<Int>) in pointer.reduce(0, +) }\n}"
                    ),
                    .passes(
                        "declared contract",
                        at: "Sources/Kernel Core/Kernel.swift",
                        "public enum Kernel {\n    @unsafe public static func read(_ buffer: UnsafeMutableRawPointer) {}\n"
                            + "    @_spi(Syscall) public static func open(_ path: UnsafePointer<CChar>) {}\n}\n"
                            + "extension UnsafeRawPointer {\n    public func advanced(by size: Size) -> UnsafeRawPointer { self }\n}"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Memory Core Tests/Fixture.swift",
                        "public func fixture(_ pointer: UnsafeRawPointer) {}"
                    ),
                ]
            )
        }
    }
#endif
