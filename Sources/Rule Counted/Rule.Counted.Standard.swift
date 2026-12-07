public import Rule_Model

extension Rule.Counted {
    /// The standard library's types a generic parameter can be given, in the order they are tried, with the
    /// protocols each conforms to and its associated types; and the standard generic types an extension can name.
    public enum Standard {}
}

extension Rule.Counted.Standard {
    static let common: Swift.Set<Swift.String> = [
        "Copyable", "Escapable", "Sendable", "SendableMetatype", "Equatable", "Hashable", "Codable", "Encodable",
        "Decodable", "CustomStringConvertible", "CustomDebugStringConvertible", "CustomReflectable",
    ]

    static let numeric: Swift.Set<Swift.String> = [
        "Comparable", "Numeric", "AdditiveArithmetic", "Strideable", "ExpressibleByIntegerLiteral",
        "LosslessStringConvertible", "BitwiseCopyable", "CVarArg",
    ]

    static let integer: Swift.Set<Swift.String> = ["BinaryInteger", "FixedWidthInteger"]

    static let collection: Swift.Set<Swift.String> = [
        "Sequence", "Collection", "BidirectionalCollection", "RangeReplaceableCollection",
    ]

    /// The candidates, `Array<E>` with its element written as `E`.
    static let candidates: [Candidate] = [
        .init(
            spelled: "Int",
            protocols: common.union(numeric).union(integer).union(["SignedInteger", "SignedNumeric"]),
            associated: ["Magnitude": "UInt", "Stride": "Int", "IntegerLiteralType": "Int", "Words": "Int.Words"]
        ),
        .init(
            spelled: "UInt",
            protocols: common.union(numeric).union(integer).union(["UnsignedInteger"]),
            associated: ["Magnitude": "UInt", "Stride": "Int", "IntegerLiteralType": "UInt", "Words": "UInt.Words"]
        ),
        .init(
            spelled: "UInt8",
            protocols: common.union(numeric).union(integer).union(["UnsignedInteger"]),
            associated: ["Magnitude": "UInt8", "Stride": "Int", "IntegerLiteralType": "UInt8", "Words": "UInt8.Words"]
        ),
        .init(
            spelled: "Double",
            protocols: common.union(numeric).union([
                "SignedNumeric", "FloatingPoint", "BinaryFloatingPoint", "ExpressibleByFloatLiteral",
            ]),
            associated: ["Magnitude": "Double", "Stride": "Double", "Exponent": "Int"]
        ),
        .init(
            spelled: "Bool",
            protocols: common.union(["LosslessStringConvertible", "ExpressibleByBooleanLiteral", "BitwiseCopyable"]),
            associated: [:]
        ),
        .init(
            spelled: "Array<E>",
            protocols: common.union(collection).union([
                "RandomAccessCollection", "MutableCollection", "ExpressibleByArrayLiteral",
            ]),
            associated: [
                "Element": "E", "Index": "Int", "SubSequence": "ArraySlice<E>", "Indices": "Range<Int>",
                "Iterator": "IndexingIterator<Array<E>>",
            ]
        ),
        .init(
            spelled: "String",
            protocols: common.union(collection).union([
                "Comparable", "StringProtocol", "TextOutputStream", "TextOutputStreamable", "ExpressibleByStringLiteral",
                "ExpressibleByUnicodeScalarLiteral", "ExpressibleByExtendedGraphemeClusterLiteral",
                "ExpressibleByStringInterpolation", "LosslessStringConvertible",
            ]),
            associated: ["Element": "Character", "SubSequence": "Substring", "Index": "String.Index", "Iterator": "String.Iterator"]
        ),
        .init(
            spelled: "Set<E>",
            protocols: common.union(["Sequence", "Collection", "SetAlgebra", "ExpressibleByArrayLiteral"]),
            associated: ["Element": "E", "Index": "Set<E>.Index", "SubSequence": "Slice<Set<E>>", "Iterator": "Set<E>.Iterator"]
        ),
        .init(
            spelled: "SystemRandomNumberGenerator",
            protocols: ["Copyable", "Escapable", "Sendable", "SendableMetatype", "RandomNumberGenerator", "BitwiseCopyable"],
            associated: [:]
        ),
        .init(
            spelled: "CancellationError",
            protocols: ["Copyable", "Escapable", "Sendable", "SendableMetatype", "Error", "Equatable", "Hashable"],
            associated: [:]
        ),
        .init(
            spelled: "Never",
            protocols: [
                "Copyable", "Escapable", "Sendable", "SendableMetatype", "Error", "Equatable", "Hashable", "Comparable",
                "BitwiseCopyable",
            ],
            associated: [:]
        ),
    ]

    /// Every protocol some candidate conforms to: an extension of one of them is a call on that candidate.
    static let protocols: Swift.Set<Swift.String> = candidates.reduce(into: []) { $0.formUnion($1.protocols) }

    /// The standard generic types, by name, with their generic parameters and what they require of them.
    static let generics: [Swift.String: Rule.Counted.Shape] = [
        "Array": .init(parameters: ["Element"], requirements: []),
        "ContiguousArray": .init(parameters: ["Element"], requirements: []),
        "ArraySlice": .init(parameters: ["Element"], requirements: []),
        "Set": .init(parameters: ["Element"], requirements: [.init(subject: "Element", protocols: ["Hashable"])]),
        "Dictionary": .init(parameters: ["Key", "Value"], requirements: [.init(subject: "Key", protocols: ["Hashable"])]),
        "Optional": .init(parameters: ["Wrapped"], requirements: []),
        "Result": .init(parameters: ["Success", "Failure"], requirements: [.init(subject: "Failure", protocols: ["Error"])]),
        "Range": .init(parameters: ["Bound"], requirements: [.init(subject: "Bound", protocols: ["Comparable"])]),
        "ClosedRange": .init(parameters: ["Bound"], requirements: [.init(subject: "Bound", protocols: ["Comparable"])]),
    ]

    /// The literal each standard type a parameter can take is written with.
    static let literals: [Swift.String: Swift.String] = [
        "Int": "1", "Int8": "1", "Int16": "1", "Int32": "1", "Int64": "1", "Int128": "1",
        "UInt": "1", "UInt8": "1", "UInt16": "1", "UInt32": "1", "UInt64": "1", "UInt128": "1",
        "Double": "1.5", "Float": "1.5", "Bool": "true", "Void": "()", "()": "()",
        "String": "\"a\"", "Substring": "\"a\"", "Character": "\"a\"", "StaticString": "\"a\"", "Unicode.Scalar": "\"a\"", "CancellationError": "CancellationError()", "Hasher": "Hasher()",
        "SystemRandomNumberGenerator": "SystemRandomNumberGenerator()",
        "[UInt8]": "[1, 2, 3]", "[Int]": "[1, 2, 3]", "[String]": "[\"a\", \"b\"]",
    ]
}
