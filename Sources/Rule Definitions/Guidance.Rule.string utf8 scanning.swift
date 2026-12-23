#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `string utf8 scanning`: Self {
            Self(
                "string utf8 scanning",
                statement: "`.unicodeScalars` access is the wrong code-unit view for Foundation-free string scanning.",
                reason: "Use `.utf8` — byte-literal matching is O(n), no Unicode table dependency, and the correct semantics "
                    + "for newline discovery, substring search, percent decoding, path component splitting. An algorithm "
                    + "DEFINED over Unicode scalars / code points rather than bytes — e.g. RFC 3492 Punycode, or a Unicode "
                    + "normalization / case-mapping algorithm — is not reported: the declaration that reads the scalars "
                    + "returns `Unicode.Scalar` values, takes a function of them, or compares a scalar's `value` with a "
                    + "number; a `for` loop body or closure predicate over the scalars consults their `properties`. The "
                    + "code changes: scan `.utf8`; a code-point algorithm takes or returns `Unicode.Scalar` values.",
                basis: .judgement("IMPL-089"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each read of `.unicodeScalars`; a file that imports Foundation, an append, a read that consults "
                        + "`properties` and a declaration that works in code points are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "scalar append",
                        at: "Sources/Idiom Consumer/Append.swift",
                        "func build(_ text: inout String, _ scalar: Unicode.Scalar) { text.unicodeScalars.append(scalar) }"
                    ),
                    .breach(
                        "unicode scalars",
                        at: "Sources/String Core/UnicodeScalars.swift",
                        "func scan(content: String) { _ = content.unicodeScalars.firstIndex(of: \"x\") }"
                    ),
                    .passes(
                        "utf8",
                        at: "Sources/String Core/UTF8.swift",
                        "func scan(content: String) { _ = content.utf8.firstIndex(of: 0x78) }"
                    ),
                    .passes(
                        "general category",
                        at: "Sources/String Core/Printable.swift",
                        "func printable(_ text: String) -> Bool { text.unicodeScalars.allSatisfy { $0.properties.generalCategory != "
                            + ".control } }"
                    ),
                    .passes(
                        "code point ranges",
                        at: "Sources/String Core/CodePoints.swift",
                        "func encode(_ input: String) -> [Unicode.Scalar] { Array(input.unicodeScalars).filter { $0.value < 0x80 } }\n"
                            + "func controls(_ text: String) -> Bool { for scalar in text.unicodeScalars { "
                            + "if scalar.value <= 0x1F { return true } }; return false }\n"
                            + "func valid(_ text: String, allowing allowed: (Unicode.Scalar) -> Bool) -> Bool { "
                            + "var scalars = text.unicodeScalars.makeIterator(); while let scalar = scalars.next() { "
                            + "guard allowed(scalar) else { return false } }; return true }"
                    ),
                    .breach(
                        "value beside a byte search",
                        at: "Sources/String Core/Count.swift",
                        "func scan(content: String) -> Int { _ = content.unicodeScalars.firstIndex(of: \"x\"); return count.value }"
                    ),
                    .passes(
                        "Foundation",
                        at: "Sources/String Foundation Integration/UnicodeScalars.swift",
                        "import Foundation\nfunc scan(content: String) { _ = content.unicodeScalars.firstIndex(of: \"x\") }"
                    ),
                ]
            )
        }
    }
#endif
