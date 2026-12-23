#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `bounded index static capacity`: Self {
            Self(
                "bounded index static capacity",
                statement: "subscript on a static-capacity type (`<let N: Int>`) takes a raw `Int` index — the capacity bound "
                    + "is dropped from the type system.",
                reason: "Use `Index<Element>.Bounded<N>` so the index cannot exceed `N` at authoring time. Per [IMPL-052], "
                    + "unbounded variants MUST NOT co-exist alongside bounded ones — bounded is the sole public API.",
                basis: .judgement("IMPL-050"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `Int` parameter of a subscript in a type with a `let` generic parameter, or in an extension of one; "
                        + "other types are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "raw Int",
                        at: "Sources/Idiom Core/RawIndex.swift",
                        "struct Buffer<let N: Int> { subscript(index: Int) -> Int { 0 } }"
                    ),
                    .passes(
                        "bounded",
                        at: "Sources/Idiom Core/BoundedIndex.swift",
                        "struct Buffer<let N: Int> { subscript(index: Index<Int>.Bounded<N>) -> Int { 0 } }"
                    ),
                    .breach(
                        "raw Int in same-file extension",
                        at: "Sources/Idiom Core/ExtensionIndex.swift",
                        "struct Buffer<let N: Int> {}\nextension Buffer { subscript(index: Int) -> Int { 0 } }"
                    ),
                    .breach(
                        "nested type extension",
                        at: "Sources/Idiom Core/NestedExtensionIndex.swift",
                        "extension Bitset { struct Static<let N: Int> {} }\nextension Bitset.Static { subscript(index: Int) -> Bool { false } }"
                    ),
                    .passes(
                        "extension of a dynamic type",
                        at: "Sources/Idiom Core/OtherIndex.swift",
                        "struct Buffer<let N: Int> {}\nstruct Other {}\nextension Other { subscript(index: Int) -> Int { 0 } }"
                    ),
                    .passes(
                        "dynamic",
                        at: "Sources/Idiom Core/DynamicIndex.swift",
                        "struct Buffer { subscript(index: Int) -> Int { 0 } }"
                    ),
                ]
            )
        }
    }
#endif
