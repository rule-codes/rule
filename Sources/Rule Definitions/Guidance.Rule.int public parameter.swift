#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `int public parameter`: Self {
            Self(
                "int public parameter",
                statement: "public function/initializer/subscript signature has a bare `Int` parameter or return.",
                reason: "Say what the number is: a count takes `Cardinal` or `Index<T>.Count`; a position takes `Ordinal` or "
                    + "`Index<T>`.",
                basis: .judgement("IMPL-010"),
                fix: nil,
                cases: [
                    .init(
                        "parameter",
                        "public function/initializer/subscript signature has a bare `Int` parameter. Say what the number is: a count "
                            + "takes `Cardinal` or `Index<T>.Count`; a position takes `Ordinal` or `Index<T>`; a mathematical operand (the "
                            + "degree of a root, an exponent, a sign, a factor) is generic over `BinaryInteger`. A count or a position is "
                            + "never generic over `BinaryInteger`: that still accepts an `Int`. Convert via a boundary overload internally: "
                            + "`Int(bitPattern:)` lives in one place, once, forever (per [IMPL-010])."
                    ),
                    .init(
                        "return",
                        "public function/subscript returns a bare `Int`. Say what the number is: a count is a `Cardinal` or an "
                            + "`Index<T>.Count`, a position an `Ordinal` or an `Index<T>`, so that consumers see typed intent rather than a "
                            + "raw machine integer."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "bare `Int` parameters and returns of public functions, initializers and subscripts; literal and raw value "
                        + "witnesses, `#line` and `#column` defaults, result builder methods and a package that owns the integer "
                        + "vocabulary are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "witnesses and source location",
                        at: "Sources/Naming Core/Witness.swift",
                        "public struct Count: ExpressibleByIntegerLiteral, RawRepresentable { public init(integerLiteral value: Int) {}; "
                            + "public init?(rawValue: Int) {}; public init?(exactly value: Int) {} }\n"
                            + "public func check(_ ok: Cardinal, line: Int = #line, column: Int = #column) {}\n"
                            + "public struct Decimal: FloatingPoint { public init(sign: FloatingPointSign, exponent: Int, "
                            + "significand: Decimal) {} }"
                    ),
                    .breach(
                        "public int",
                        at: "Sources/Naming Core/PublicInt.swift",
                        "public func read(count: Int) {}"
                    ),
                    .passes(
                        "internal int",
                        at: "Sources/Naming Core/InternalInt.swift",
                        "func read(count: Int) {}"
                    ),
                    .passes(
                        "cardinal",
                        at: "Sources/Naming Core/Cardinal.swift",
                        "public func read(count: Cardinal) {}"
                    ),
                ]
            )
        }
    }
#endif
