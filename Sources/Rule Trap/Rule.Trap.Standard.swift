#if Command
    internal import Rule

    extension Rule.Trap {
        enum Standard {}
    }

    extension Rule.Trap.Standard {
        static var total: Swift.Set<Swift.String> {
            [
                "==", "!=", "<", ">", "<=", ">=", "&&", "||", "!", "??", "~=", "===", "!==", "&", "|", "^", "~", "<<", ">>", "&+", "&-", "&*",
                "&<<", "&>>", "&=", "|=", "^=",
                "count", "isEmpty", "first", "last", "indices", "startIndex", "endIndex", "utf8", "utf16", "unicodeScalars", "description",
                "debugDescription", "hashValue", "isZero", "magnitude", "isASCII", "isNumber", "isLetter", "isWhitespace", "isNewline",
                "isUppercase", "isLowercase", "isHexDigit", "isWholeNumber", "asciiValue", "wholeNumberValue", "hexDigitValue", "value", "keys",
                "values", "underestimatedCount", "capacity", "rawValue", "isFinite", "isNaN", "isInfinite", "bitWidth", "nonzeroBitCount",
                "leadingZeroBitCount", "trailingZeroBitCount", "byteSwapped", "bigEndian", "littleEndian", "bitPattern", "significand",
                "exponent", "lazy", "isContiguousUTF8", "properties", "isAlphabetic", "isWhitespace", "max", "min", "zero", "pi", "infinity",
                "nan", "ulp", "isNormal", "sign", "allCases", "self",
                "append", "contains", "hasPrefix", "hasSuffix", "firstIndex", "lastIndex", "map", "compactMap", "flatMap", "filter", "reduce",
                "forEach", "sorted", "sort", "reversed", "reverse", "enumerated", "zip", "joined", "split", "allSatisfy", "starts",
                "elementsEqual", "lexicographicallyPrecedes", "insert", "remove", "popLast", "popFirst", "removeAll", "union",
                "intersection", "subtracting", "symmetricDifference", "formUnion", "formIntersection", "subtract", "isSubset", "isSuperset",
                "isStrictSubset", "isDisjoint", "updateValue", "removeValue", "merge", "merging", "combine", "hash", "shuffled",
                "randomElement", "lowercased", "uppercased", "print", "debugPrint", "swap", "isMultiple", "signum", "mapValues",
                "compactMapValues", "withUnsafeBufferPointer", "withUnsafeMutableBufferPointer", "withUnsafeBytes",
                "withUnsafeMutableBytes", "withContiguousStorageIfAvailable", "withUTF8", "withLock", "drop", "addingReportingOverflow",
                "subtractingReportingOverflow", "multipliedReportingOverflow", "dividedReportingOverflow", "multipliedFullWidth",
                "partitioningIndex", "partition", "difference", "distance", "readLine", "rounded", "squareRoot",
                "isEqual", "makeIterator", "next", "appendInterpolation", "appendLiteral", "success", "failure", "some", "none",
                "assumingMemoryBound", "withCheckedContinuation", "withCheckedThrowingContinuation", "withUnsafeContinuation",
                "withTaskCancellationHandler", "cancel", "checkCancellation", "_overrideLifetime", "encodeAtomicRepresentation", "decodeAtomicRepresentation",
            ]
        }

        static func synchronized(_ usr: Swift.String, _ name: Swift.String) -> Swift.Bool {
            let names: Swift.Set<Swift.String> = [
                "init", "load", "store", "exchange", "compareExchange", "weakCompareExchange", "wrappingAdd", "wrappingSubtract",
                "bitwiseAnd", "bitwiseOr", "bitwiseXor", "logicalAnd", "logicalOr", "logicalXor", "min", "max", "withLock",
                "withLockIfAvailable",
            ]
            return usr.hasPrefix("s:15Synchronization") && names.contains(name)
        }

        static var countTaking: Swift.Set<Swift.String> {
            ["prefix", "suffix", "dropFirst", "dropLast", "reserveCapacity"]
        }

        static var removing: Swift.Set<Swift.String> {
            ["removeLast", "removeFirst"]
        }

        static var arithmetic: Swift.Set<Swift.String> {
            ["+", "-", "*", "/", "%", "+=", "-=", "*=", "/=", "%="]
        }

        static var comparisons: Swift.Set<Swift.String> {
            ["==", "!=", "<", ">", "<=", ">="]
        }

        static var traps: [Swift.String: Rule.Trap.Kind] {
            [
                "fatalError": .fatal, "preconditionFailure": .precondition, "precondition": .precondition, "assert": .assertion,
                "assertionFailure": .assertion,
            ]
        }

        static func syntax(_ usr: Swift.String, _ name: Swift.String) -> Swift.Bool {
            let modules = ["s:11SwiftSyntax", "s:11SwiftParser", "s:18SwiftParserBuilder", "s:19SwiftSyntaxBuilder", "s:14SwiftOperators"]
            return name != "cast" && modules.contains { usr.hasPrefix($0) }
        }

        static func declares(_ usr: Swift.String) -> Swift.Bool {
            usr.hasPrefix("s:s") || usr.hasPrefix("s:S")
        }
    }
#endif
