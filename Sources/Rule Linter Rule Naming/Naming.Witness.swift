#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization

    extension Naming {
        internal enum Witness {}
    }

    extension Naming.Witness {
        internal static func spans(
            in source: borrowing Lint.Source.Parsed
        ) -> [(start: SourceLocation, end: SourceLocation)] {
            var known = Lint.Rule.Scope.File.root(of: source).map(package(root:)) ?? [:]
            for (path, value) in protocols(in: source.tree) { known[path] = value }
            let conformances = Census.conformances(in: source.tree)
            guard !conformances.isEmpty else { return [] }
            let converter = source.converter
            return Finder.spans(in: source.tree, conformances: conformances, known: known).map { span in
                (converter.location(for: span.lowerBound), converter.location(for: span.upperBound))
            }
        }
    }

    extension Naming.Witness {
        internal static func path(_ text: Swift::String) -> Swift::String {
            var out = ""
            var depth = 0
            for character in text where character != "`" && !character.isWhitespace {
                if character == "<" {
                    depth += 1
                    continue
                }
                if character == ">" {
                    depth -= 1
                    continue
                }
                if depth == 0 { out.append(character) }
            }
            return out.split(separator: ".").map { component in
                let parts = component.split(separator: ":", omittingEmptySubsequences: true)
                return Swift::String(parts.last ?? component)
            }.joined(separator: ".")
        }

        internal static func paths(_ clause: InheritanceClauseSyntax?) -> [Swift::String] {
            guard let clause else { return [] }
            return clause.inheritedTypes.flatMap { inherited in
                inherited.type.trimmedDescription.split(separator: "&").map { Swift::String($0) }
            }
            .filter { !$0.trimmingPrefix(while: \.isWhitespace).hasPrefix("~") }
            .map(path)
        }

        private static func spelling(_ token: TokenSyntax) -> Swift::String {
            token.text.filter { $0 != "`" }
        }

        private static func isOperator(_ token: TokenSyntax) -> Swift::Bool {
            switch token.tokenKind {
            case .binaryOperator, .prefixOperator, .postfixOperator: true
            default: false
            }
        }

        internal static func key(_ decl: DeclSyntax) -> Swift::String? {
            if let function = decl.as(FunctionDeclSyntax.self) {
                let unlabeled = isOperator(function.name)
                let labels = function.signature.parameterClause.parameters.map { parameter in
                    unlabeled ? "_:" : spelling(parameter.firstName) + ":"
                }
                return spelling(function.name) + "(" + labels.joined() + ")"
            }
            if let initializer = decl.as(InitializerDeclSyntax.self) {
                let labels = initializer.signature.parameterClause.parameters.map { spelling($0.firstName) + ":" }
                return "init(" + labels.joined() + ")"
            }
            if let subscriptDecl = decl.as(SubscriptDeclSyntax.self) {
                let labels = subscriptDecl.parameterClause.parameters.map { parameter in
                    (parameter.secondName == nil ? "_" : spelling(parameter.firstName)) + ":"
                }
                return "subscript(" + labels.joined() + ")"
            }
            if let variable = decl.as(VariableDeclSyntax.self), variable.bindings.count == 1,
                let pattern = variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self)
            {
                return spelling(pattern.identifier)
            }
            if let associated = decl.as(AssociatedTypeDeclSyntax.self) { return spelling(associated.name) }
            if let alias = decl.as(TypeAliasDeclSyntax.self) { return spelling(alias.name) }
            if let type = Lint.Scope.Declaration.nominal(decl) { return spelling(type.name) }
            return nil
        }

        internal static func members(_ block: MemberBlockSyntax) -> [DeclSyntax] {
            var out: [DeclSyntax] = []
            func collect(_ list: MemberBlockItemListSyntax) {
                for item in list {
                    if let condition = item.decl.as(IfConfigDeclSyntax.self) {
                        for clause in condition.clauses {
                            if case .decls(let nested)? = clause.elements { collect(nested) }
                        }
                    } else {
                        out.append(item.decl)
                    }
                }
            }
            collect(block.members)
            return out
        }
    }

    extension Naming.Witness {
        internal static func protocols(in tree: SourceFileSyntax) -> [Swift::String: Contract] {
            Collector.protocols(in: tree)
        }

        // SAFETY: guards a per-root protocol contract cache shared by synchronous lint rule checks running in parallel.
        private static let cache = Mutex<[Swift::String: [Swift::String: Contract]]>([:])

        internal static func package(root: Swift::String) -> [Swift::String: Contract] {
            if let hit = cache.withLock({ $0[root] }) { return hit }
            var found: [Swift::String: Contract] = [:]
            let directory: File.Directory?
            do { directory = try File.Directory(validating: root + "/Sources") } catch { directory = nil }
            if let directory {
                for file in Lint.Rule.Scope.File.sources(under: directory) {
                    guard let text = Lint.Rule.Scope.File.text(at: file), text.contains("protocol") else { continue }
                    for (path, value) in protocols(in: Parser.parse(source: text)) { found[path] = value }
                }
            }
            for checkout in checkouts(root: root) {
                let sources: File.Directory
                do { sources = try File.Directory(validating: checkout + "/Sources") } catch { continue }
                for file in Lint.Rule.Scope.File.sources(under: sources) {
                    guard let text = Lint.Rule.Scope.File.text(at: file), text.contains("protocol") else { continue }
                    for (path, value) in protocols(in: Parser.parse(source: text)) where found[path] == nil {
                        found[path] = value
                    }
                }
            }
            cache.withLock { $0[root] = found }
            return found
        }

        internal static func checkouts(root: Swift::String) -> [Swift::String] {
            guard let text = Lint.Rule.Scope.File.text(at: root + "/Package.swift") else { return [] }
            let reader = Dependencies(in: Parser.parse(source: text))
            var out: [Swift::String] = []
            for relative in reader.paths where Lint.Rule.Scope.File.isFile(root + "/" + relative + "/Package.swift") {
                out.append(root + "/" + relative)
            }
            for url in reader.urls {
                var trimmed = url
                while trimmed.hasSuffix("/") { trimmed.removeLast() }
                let tail = trimmed.split(separator: "/").suffix(2).map(Swift::String.init)
                guard tail.count == 2, var name = tail.last else { continue }
                if name.hasSuffix(".git") { name = Swift::String(name.dropLast(4)) }
                let candidates = [
                    root + "/../../" + tail[0] + "/" + name,
                    root + "/.build/checkouts/" + name,
                    root + "/.build/checkouts/" + name.lowercased(),
                ]
                if let found = candidates.first(where: { Lint.Rule.Scope.File.isFile($0 + "/Package.swift") }) {
                    out.append(found)
                }
            }
            return out
        }

        internal static func resolve(
            _ contract: Swift::String,
            in known: [Swift::String: Contract]
        ) -> [Contract] {
            if let exact = known[contract] ?? standard[contract] { return [exact] }
            let suffix = "." + contract
            return (known.merging(standard) { own, _ in own }).compactMap { candidate, value in
                candidate.hasSuffix(suffix) || contract.hasSuffix("." + candidate) ? value : nil
            }
        }

        internal static func requirements(
            of paths: [Swift::String],
            in known: [Swift::String: Contract]
        ) -> Swift::Set<Swift::String> {
            var seen: Swift::Set<Swift::String> = []
            var pending = paths
            var out: Swift::Set<Swift::String> = []
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                for found in resolve(next, in: known) {
                    out.formUnion(found.requirements)
                    pending.append(contentsOf: found.refines)
                }
            }
            return out
        }
    }

    extension Naming.Witness {
    }

    extension Naming.Witness {
        internal static let standard: [Swift::String: Contract] = [
            "Actor": Contract(
                refines: ["AnyObject", "Sendable"],
                requirements: [
                    "unownedExecutor"
                ]
            ),
            "AdditiveArithmetic": Contract(
                refines: ["Equatable"],
                requirements: [
                    "+(_:_:)",
                    "+=(_:_:)",
                    "-(_:_:)",
                    "-=(_:_:)",
                    "zero",
                ]
            ),
            "AsyncIteratorProtocol": Contract(
                refines: [],
                requirements: [
                    "Element",
                    "Failure",
                    "next()",
                    "next(isolation:)",
                ]
            ),
            "AsyncSequence": Contract(
                refines: [],
                requirements: [
                    "AsyncIterator",
                    "Element",
                    "Failure",
                    "makeAsyncIterator()",
                ]
            ),
            "AtomicOptionalRepresentable": Contract(
                refines: ["AtomicRepresentable"],
                requirements: [
                    "AtomicOptionalRepresentation",
                    "decodeAtomicOptionalRepresentation(_:)",
                    "encodeAtomicOptionalRepresentation(_:)",
                ]
            ),
            "AtomicRepresentable": Contract(
                refines: [],
                requirements: [
                    "AtomicRepresentation",
                    "decodeAtomicRepresentation(_:)",
                    "encodeAtomicRepresentation(_:)",
                ]
            ),
            "BidirectionalCollection": Contract(
                refines: ["Collection"],
                requirements: [
                    "Element",
                    "Index",
                    "Indices",
                    "SubSequence",
                    "distance(from:to:)",
                    "endIndex",
                    "formIndex(after:)",
                    "formIndex(before:)",
                    "index(_:offsetBy:)",
                    "index(_:offsetBy:limitedBy:)",
                    "index(after:)",
                    "index(before:)",
                    "indices",
                    "startIndex",
                    "subscript(_:)",
                ]
            ),
            "BinaryFloatingPoint": Contract(
                refines: ["ExpressibleByFloatLiteral", "FloatingPoint"],
                requirements: [
                    "RawExponent",
                    "RawSignificand",
                    "binade",
                    "exponentBitCount",
                    "exponentBitPattern",
                    "init(_:)",
                    "init(exactly:)",
                    "init(sign:exponentBitPattern:significandBitPattern:)",
                    "significandBitCount",
                    "significandBitPattern",
                    "significandWidth",
                ]
            ),
            "BinaryInteger": Contract(
                refines: ["CustomStringConvertible", "Hashable", "Numeric", "Strideable"],
                requirements: [
                    "%(_:_:)",
                    "%=(_:_:)",
                    "&(_:_:)",
                    "&=(_:_:)",
                    "*(_:_:)",
                    "*=(_:_:)",
                    "+(_:_:)",
                    "+=(_:_:)",
                    "-(_:_:)",
                    "-=(_:_:)",
                    "/(_:_:)",
                    "/=(_:_:)",
                    "<<(_:_:)",
                    "<<=(_:_:)",
                    ">>(_:_:)",
                    ">>=(_:_:)",
                    "Words",
                    "^(_:_:)",
                    "^=(_:_:)",
                    "_binaryLogarithm()",
                    "_lowWord",
                    "bitWidth",
                    "init(_:)",
                    "init(clamping:)",
                    "init(exactly:)",
                    "init(truncatingIfNeeded:)",
                    "isMultiple(of:)",
                    "isSigned",
                    "quotientAndRemainder(dividingBy:)",
                    "signum()",
                    "trailingZeroBitCount",
                    "words",
                    "|(_:_:)",
                    "|=(_:_:)",
                    "~(_:)",
                ]
            ),
            "BitwiseCopyable": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "BorrowingIteratorProtocol": Contract(
                refines: [],
                requirements: [
                    "Element",
                    "Failure",
                    "nextSpan(maxCount:)",
                    "skip(by:)",
                ]
            ),
            "CVarArg": Contract(
                refines: [],
                requirements: [
                    "_cVarArgEncoding"
                ]
            ),
            "CaseIterable": Contract(
                refines: [],
                requirements: [
                    "AllCases",
                    "allCases",
                ]
            ),
            "Clock": Contract(
                refines: ["Sendable"],
                requirements: [
                    "Duration",
                    "Instant",
                    "minimumResolution",
                    "now",
                    "sleep(until:tolerance:)",
                ]
            ),
            "CodingKey": Contract(
                refines: ["CustomDebugStringConvertible", "CustomStringConvertible", "Sendable"],
                requirements: [
                    "init(intValue:)",
                    "init(stringValue:)",
                    "intValue",
                    "stringValue",
                ]
            ),
            "CodingKeyRepresentable": Contract(
                refines: [],
                requirements: [
                    "codingKey",
                    "init(codingKey:)",
                ]
            ),
            "Collection": Contract(
                refines: ["Sequence"],
                requirements: [
                    "Element",
                    "Index",
                    "IndexDistance",
                    "Indices",
                    "Iterator",
                    "SubSequence",
                    "_Element",
                    "_customIndexOfEquatableElement(_:)",
                    "_customLastIndexOfEquatableElement(_:)",
                    "_failEarlyRangeCheck(_:bounds:)",
                    "count",
                    "distance(from:to:)",
                    "endIndex",
                    "formIndex(after:)",
                    "index(_:offsetBy:)",
                    "index(_:offsetBy:limitedBy:)",
                    "index(after:)",
                    "indices",
                    "isEmpty",
                    "makeIterator()",
                    "startIndex",
                    "subscript(_:)",
                ]
            ),
            "Comparable": Contract(
                refines: ["Equatable"],
                requirements: [
                    "<(_:_:)",
                    "<=(_:_:)",
                    ">(_:_:)",
                    ">=(_:_:)",
                ]
            ),
            "ConvertibleFromBytes": Contract(
                refines: ["BitwiseCopyable"],
                requirements: [

                ]
            ),
            "ConvertibleToBytes": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "Copyable": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "CustomDebugStringConvertible": Contract(
                refines: [],
                requirements: [
                    "debugDescription"
                ]
            ),
            "CustomLeafReflectable": Contract(
                refines: ["CustomReflectable"],
                requirements: [

                ]
            ),
            "CustomPlaygroundDisplayConvertible": Contract(
                refines: [],
                requirements: [
                    "playgroundDescription"
                ]
            ),
            "CustomReflectable": Contract(
                refines: [],
                requirements: [
                    "customMirror"
                ]
            ),
            "CustomStringConvertible": Contract(
                refines: [],
                requirements: [
                    "description"
                ]
            ),
            "Decodable": Contract(
                refines: [],
                requirements: [
                    "init(from:)"
                ]
            ),
            "Decoder": Contract(
                refines: [],
                requirements: [
                    "codingPath",
                    "container(keyedBy:)",
                    "singleValueContainer()",
                    "unkeyedContainer()",
                    "userInfo",
                ]
            ),
            "DurationProtocol": Contract(
                refines: ["AdditiveArithmetic", "Comparable", "Sendable"],
                requirements: [
                    "*(_:_:)",
                    "*=(_:_:)",
                    "/(_:_:)",
                    "/=(_:_:)",
                ]
            ),
            "Encodable": Contract(
                refines: [],
                requirements: [
                    "encode(to:)"
                ]
            ),
            "Encoder": Contract(
                refines: [],
                requirements: [
                    "codingPath",
                    "container(keyedBy:)",
                    "singleValueContainer()",
                    "unkeyedContainer()",
                    "userInfo",
                ]
            ),
            "Equatable": Contract(
                refines: [],
                requirements: [
                    "==(_:_:)"
                ]
            ),
            "Error": Contract(
                refines: ["Sendable"],
                requirements: [
                    "_code",
                    "_domain",
                    "_userInfo",
                ]
            ),
            "Escapable": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "Executor": Contract(
                refines: ["AnyObject", "Sendable"],
                requirements: [
                    "enqueue(_:)"
                ]
            ),
            "ExpressibleByArrayLiteral": Contract(
                refines: [],
                requirements: [
                    "ArrayLiteralElement",
                    "init(arrayLiteral:)",
                ]
            ),
            "ExpressibleByBooleanLiteral": Contract(
                refines: [],
                requirements: [
                    "BooleanLiteralType",
                    "init(booleanLiteral:)",
                ]
            ),
            "ExpressibleByDictionaryLiteral": Contract(
                refines: [],
                requirements: [
                    "Key",
                    "Value",
                    "init(dictionaryLiteral:)",
                ]
            ),
            "ExpressibleByExtendedGraphemeClusterLiteral": Contract(
                refines: ["ExpressibleByUnicodeScalarLiteral"],
                requirements: [
                    "ExtendedGraphemeClusterLiteralType",
                    "init(extendedGraphemeClusterLiteral:)",
                ]
            ),
            "ExpressibleByFloatLiteral": Contract(
                refines: [],
                requirements: [
                    "FloatLiteralType",
                    "init(floatLiteral:)",
                ]
            ),
            "ExpressibleByIntegerLiteral": Contract(
                refines: [],
                requirements: [
                    "IntegerLiteralType",
                    "init(integerLiteral:)",
                ]
            ),
            "ExpressibleByNilLiteral": Contract(
                refines: [],
                requirements: [
                    "init(nilLiteral:)"
                ]
            ),
            "ExpressibleByStringInterpolation": Contract(
                refines: ["ExpressibleByStringLiteral"],
                requirements: [
                    "StringInterpolation",
                    "init(stringInterpolation:)",
                ]
            ),
            "ExpressibleByStringLiteral": Contract(
                refines: ["ExpressibleByExtendedGraphemeClusterLiteral"],
                requirements: [
                    "StringLiteralType",
                    "init(stringLiteral:)",
                ]
            ),
            "ExpressibleByUnicodeScalarLiteral": Contract(
                refines: [],
                requirements: [
                    "UnicodeScalarLiteralType",
                    "init(unicodeScalarLiteral:)",
                ]
            ),
            "FixedWidthInteger": Contract(
                refines: ["BinaryInteger", "LosslessStringConvertible"],
                requirements: [
                    "&*(_:_:)",
                    "&<<(_:_:)",
                    "&<<=(_:_:)",
                    "&>>(_:_:)",
                    "&>>=(_:_:)",
                    "addingReportingOverflow(_:)",
                    "bigEndian",
                    "bitWidth",
                    "byteSwapped",
                    "dividedReportingOverflow(by:)",
                    "dividingFullWidth(_:)",
                    "init(_truncatingBits:)",
                    "init(bigEndian:)",
                    "init(littleEndian:)",
                    "leadingZeroBitCount",
                    "littleEndian",
                    "max",
                    "min",
                    "multipliedFullWidth(by:)",
                    "multipliedReportingOverflow(by:)",
                    "nonzeroBitCount",
                    "remainderReportingOverflow(dividingBy:)",
                    "subtractingReportingOverflow(_:)",
                ]
            ),
            "FloatingPoint": Contract(
                refines: ["Hashable", "SignedNumeric", "Strideable"],
                requirements: [
                    "*(_:_:)",
                    "*=(_:_:)",
                    "+(_:_:)",
                    "+=(_:_:)",
                    "-(_:)",
                    "-(_:_:)",
                    "-=(_:_:)",
                    "/(_:_:)",
                    "/=(_:_:)",
                    "Exponent",
                    "addProduct(_:_:)",
                    "addingProduct(_:_:)",
                    "exponent",
                    "floatingPointClass",
                    "formRemainder(dividingBy:)",
                    "formSquareRoot()",
                    "formTruncatingRemainder(dividingBy:)",
                    "greatestFiniteMagnitude",
                    "infinity",
                    "init(_:)",
                    "init(exactly:)",
                    "init(sign:exponent:significand:)",
                    "init(signOf:magnitudeOf:)",
                    "isCanonical",
                    "isEqual(to:)",
                    "isFinite",
                    "isInfinite",
                    "isLess(than:)",
                    "isLessThanOrEqualTo(_:)",
                    "isNaN",
                    "isNormal",
                    "isSignalingNaN",
                    "isSubnormal",
                    "isTotallyOrdered(belowOrEqualTo:)",
                    "isZero",
                    "leastNonzeroMagnitude",
                    "leastNormalMagnitude",
                    "maximum(_:_:)",
                    "maximumMagnitude(_:_:)",
                    "minimum(_:_:)",
                    "minimumMagnitude(_:_:)",
                    "nan",
                    "negate()",
                    "nextDown",
                    "nextUp",
                    "pi",
                    "radix",
                    "remainder(dividingBy:)",
                    "round(_:)",
                    "rounded(_:)",
                    "sign",
                    "signalingNaN",
                    "significand",
                    "squareRoot()",
                    "truncatingRemainder(dividingBy:)",
                    "ulp",
                    "ulpOfOne",
                ]
            ),
            "GlobalActor": Contract(
                refines: [],
                requirements: [
                    "ActorType",
                    "shared",
                    "sharedUnownedExecutor",
                ]
            ),
            "Hashable": Contract(
                refines: ["Equatable"],
                requirements: [
                    "_rawHashValue(seed:)",
                    "hash(into:)",
                    "hashValue",
                ]
            ),
            "Identifiable": Contract(
                refines: [],
                requirements: [
                    "ID",
                    "id",
                ]
            ),
            "InstantProtocol": Contract(
                refines: ["Comparable", "Hashable", "Sendable"],
                requirements: [
                    "Duration",
                    "advanced(by:)",
                    "duration(to:)",
                ]
            ),
            "Iterable": Contract(
                refines: [],
                requirements: [
                    "BorrowingIterator",
                    "Element",
                    "Failure",
                    "_customContainsEquatableElement(_:)",
                    "makeBorrowingIterator()",
                    "underestimatedCount",
                ]
            ),
            "IteratorProtocol": Contract(
                refines: [],
                requirements: [
                    "Element",
                    "next()",
                ]
            ),
            "KeyedDecodingContainerProtocol": Contract(
                refines: [],
                requirements: [
                    "Key",
                    "allKeys",
                    "codingPath",
                    "contains(_:)",
                    "decode(_:forKey:)",
                    "decodeIfPresent(_:forKey:)",
                    "decodeNil(forKey:)",
                    "nestedContainer(keyedBy:forKey:)",
                    "nestedUnkeyedContainer(forKey:)",
                    "superDecoder()",
                    "superDecoder(forKey:)",
                ]
            ),
            "KeyedEncodingContainerProtocol": Contract(
                refines: [],
                requirements: [
                    "Key",
                    "codingPath",
                    "encode(_:forKey:)",
                    "encodeConditional(_:forKey:)",
                    "encodeIfPresent(_:forKey:)",
                    "encodeNil(forKey:)",
                    "nestedContainer(keyedBy:forKey:)",
                    "nestedUnkeyedContainer(forKey:)",
                    "superEncoder()",
                    "superEncoder(forKey:)",
                ]
            ),
            "LazyCollectionProtocol": Contract(
                refines: ["Collection", "LazySequenceProtocol"],
                requirements: [

                ]
            ),
            "LazySequenceProtocol": Contract(
                refines: ["Sequence"],
                requirements: [
                    "Elements",
                    "elements",
                ]
            ),
            "LosslessStringConvertible": Contract(
                refines: ["CustomStringConvertible"],
                requirements: [
                    "init(_:)"
                ]
            ),
            "MirrorPath": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "MutableCollection": Contract(
                refines: ["Collection"],
                requirements: [
                    "Element",
                    "Index",
                    "SubSequence",
                    "_withUnsafeMutableBufferPointerIfSupported(_:)",
                    "partition(by:)",
                    "subscript(_:)",
                    "swapAt(_:_:)",
                    "withContiguousMutableStorageIfAvailable(_:)",
                ]
            ),
            "Numeric": Contract(
                refines: ["AdditiveArithmetic", "ExpressibleByIntegerLiteral"],
                requirements: [
                    "*(_:_:)",
                    "*=(_:_:)",
                    "Magnitude",
                    "init(exactly:)",
                    "magnitude",
                ]
            ),
            "OptionSet": Contract(
                refines: ["RawRepresentable", "SetAlgebra"],
                requirements: [
                    "Element",
                    "init(rawValue:)",
                ]
            ),
            "RandomAccessCollection": Contract(
                refines: ["BidirectionalCollection"],
                requirements: [
                    "Element",
                    "Index",
                    "Indices",
                    "SubSequence",
                    "distance(from:to:)",
                    "endIndex",
                    "formIndex(after:)",
                    "formIndex(before:)",
                    "index(_:offsetBy:)",
                    "index(_:offsetBy:limitedBy:)",
                    "index(after:)",
                    "index(before:)",
                    "indices",
                    "startIndex",
                    "subscript(_:)",
                ]
            ),
            "RandomNumberGenerator": Contract(
                refines: [],
                requirements: [
                    "next()"
                ]
            ),
            "RangeExpression": Contract(
                refines: [],
                requirements: [
                    "Bound",
                    "contains(_:)",
                    "relative(to:)",
                ]
            ),
            "RangeReplaceableCollection": Contract(
                refines: ["Collection"],
                requirements: [
                    "SubSequence",
                    "_customRemoveLast()",
                    "_customRemoveLast(_:)",
                    "append(_:)",
                    "append(contentsOf:)",
                    "init()",
                    "init(_:)",
                    "init(repeating:count:)",
                    "insert(_:at:)",
                    "insert(contentsOf:at:)",
                    "remove(at:)",
                    "removeAll(keepingCapacity:)",
                    "removeAll(where:)",
                    "removeFirst()",
                    "removeFirst(_:)",
                    "removeSubrange(_:)",
                    "replaceSubrange(_:with:)",
                    "reserveCapacity(_:)",
                    "subscript(_:)",
                ]
            ),
            "RawRepresentable": Contract(
                refines: [],
                requirements: [
                    "RawValue",
                    "init(rawValue:)",
                    "rawValue",
                ]
            ),
            "SIMD": Contract(
                refines: ["CustomStringConvertible", "Decodable", "Encodable", "ExpressibleByArrayLiteral", "Hashable", "SIMDStorage"],
                requirements: [
                    "MaskStorage"
                ]
            ),
            "SIMDScalar": Contract(
                refines: ["BitwiseCopyable"],
                requirements: [
                    "SIMD16Storage",
                    "SIMD2Storage",
                    "SIMD32Storage",
                    "SIMD4Storage",
                    "SIMD64Storage",
                    "SIMD8Storage",
                    "SIMDMaskScalar",
                ]
            ),
            "SIMDStorage": Contract(
                refines: [],
                requirements: [
                    "Scalar",
                    "init()",
                    "scalarCount",
                    "subscript(_:)",
                ]
            ),
            "Sendable": Contract(
                refines: ["SendableMetatype"],
                requirements: [

                ]
            ),
            "SendableMetatype": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "Sequence": Contract(
                refines: [],
                requirements: [
                    "Element",
                    "Generator",
                    "Iterator",
                    "_copyContents(initializing:)",
                    "_copyToContiguousArray()",
                    "_customContainsEquatableElement(_:)",
                    "makeIterator()",
                    "underestimatedCount",
                    "withContiguousStorageIfAvailable(_:)",
                ]
            ),
            "SerialExecutor": Contract(
                refines: ["Executor"],
                requirements: [
                    "asUnownedSerialExecutor()",
                    "checkIsolated()",
                    "enqueue(_:)",
                    "isIsolatingCurrentContext()",
                    "isSameExclusiveExecutionContext(other:)",
                ]
            ),
            "SetAlgebra": Contract(
                refines: ["Equatable", "ExpressibleByArrayLiteral"],
                requirements: [
                    "Element",
                    "contains(_:)",
                    "formIntersection(_:)",
                    "formSymmetricDifference(_:)",
                    "formUnion(_:)",
                    "init()",
                    "init(_:)",
                    "insert(_:)",
                    "intersection(_:)",
                    "isDisjoint(with:)",
                    "isEmpty",
                    "isSubset(of:)",
                    "isSuperset(of:)",
                    "remove(_:)",
                    "subtract(_:)",
                    "subtracting(_:)",
                    "symmetricDifference(_:)",
                    "union(_:)",
                    "update(with:)",
                ]
            ),
            "SignedInteger": Contract(
                refines: ["BinaryInteger", "SignedNumeric"],
                requirements: [
                    "_maskingAdd(_:_:)",
                    "_maskingSubtract(_:_:)",
                ]
            ),
            "SignedNumeric": Contract(
                refines: ["Numeric"],
                requirements: [
                    "-(_:)",
                    "negate()",
                ]
            ),
            "SingleValueDecodingContainer": Contract(
                refines: [],
                requirements: [
                    "codingPath",
                    "decode(_:)",
                    "decodeNil()",
                ]
            ),
            "SingleValueEncodingContainer": Contract(
                refines: [],
                requirements: [
                    "codingPath",
                    "encode(_:)",
                    "encodeNil()",
                ]
            ),
            "Strideable": Contract(
                refines: ["Comparable"],
                requirements: [
                    "Stride",
                    "_step(after:from:by:)",
                    "advanced(by:)",
                    "distance(to:)",
                ]
            ),
            "StringInterpolationProtocol": Contract(
                refines: [],
                requirements: [
                    "StringLiteralType",
                    "appendLiteral(_:)",
                    "init(literalCapacity:interpolationCount:)",
                ]
            ),
            "StringProtocol": Contract(
                refines: ["BidirectionalCollection", "Comparable", "ExpressibleByStringInterpolation", "Hashable", "LosslessStringConvertible", "TextOutputStream", "TextOutputStreamable"],
                requirements: [
                    "SubSequence",
                    "UTF16View",
                    "UTF8View",
                    "UnicodeScalarView",
                    "hasPrefix(_:)",
                    "hasSuffix(_:)",
                    "init(cString:)",
                    "init(decoding:as:)",
                    "init(decodingCString:as:)",
                    "lowercased()",
                    "unicodeScalars",
                    "uppercased()",
                    "utf16",
                    "utf8",
                    "withCString(_:)",
                    "withCString(encodedAs:_:)",
                ]
            ),
            "TaskExecutor": Contract(
                refines: ["Executor"],
                requirements: [
                    "asUnownedTaskExecutor()",
                    "enqueue(_:)",
                ]
            ),
            "TextOutputStream": Contract(
                refines: [],
                requirements: [
                    "_lock()",
                    "_unlock()",
                    "_writeASCII(_:)",
                    "write(_:)",
                ]
            ),
            "TextOutputStreamable": Contract(
                refines: [],
                requirements: [
                    "write(to:)"
                ]
            ),
            "UnicodeCodec": Contract(
                refines: ["_UnicodeEncoding"],
                requirements: [
                    "_nullCodeUnitOffset(in:)",
                    "decode(_:)",
                    "encode(_:into:)",
                    "init()",
                ]
            ),
            "UnkeyedDecodingContainer": Contract(
                refines: [],
                requirements: [
                    "codingPath",
                    "count",
                    "currentIndex",
                    "decode(_:)",
                    "decodeIfPresent(_:)",
                    "decodeNil()",
                    "isAtEnd",
                    "nestedContainer(keyedBy:)",
                    "nestedUnkeyedContainer()",
                    "superDecoder()",
                ]
            ),
            "UnkeyedEncodingContainer": Contract(
                refines: [],
                requirements: [
                    "codingPath",
                    "count",
                    "encode(_:)",
                    "encode(contentsOf:)",
                    "encodeConditional(_:)",
                    "encodeNil()",
                    "nestedContainer(keyedBy:)",
                    "nestedUnkeyedContainer()",
                    "superEncoder()",
                ]
            ),
            "UnsafeSendable": Contract(
                refines: ["Sendable"],
                requirements: [

                ]
            ),
            "UnsignedInteger": Contract(
                refines: ["BinaryInteger"],
                requirements: [

                ]
            ),
            "_AnyCollectionProtocol": Contract(
                refines: ["Collection"],
                requirements: [
                    "_boxID"
                ]
            ),
            "_AnyHashableBox": Contract(
                refines: [],
                requirements: [
                    "_base",
                    "_canonicalBox",
                    "_downCastConditional(into:)",
                    "_hash(into:)",
                    "_hashValue",
                    "_isEqual(to:)",
                    "_rawHashValue(_seed:)",
                    "_unbox()",
                ]
            ),
            "_AnyIndexBox": Contract(
                refines: ["AnyObject"],
                requirements: [
                    "_isEqual(to:)",
                    "_isLess(than:)",
                    "_typeID",
                    "_unbox()",
                ]
            ),
            "_AppendKeyPath": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "_ArrayBufferProtocol": Contract(
                refines: ["MutableCollection", "RandomAccessCollection"],
                requirements: [
                    "_copyContents(subRange:initializing:)",
                    "capacity",
                    "count",
                    "firstElementAddress",
                    "firstElementAddressIfContiguous",
                    "identity",
                    "init()",
                    "init(_buffer:shiftedToStartIndex:)",
                    "init(copying:)",
                    "isMutableAndUniquelyReferenced()",
                    "owner",
                    "replaceSubrange(_:with:elementsOf:)",
                    "requestNativeBuffer()",
                    "requestUniqueMutableBackingBuffer(minimumCapacity:)",
                    "subscript(_:)",
                    "subscriptBaseAddress",
                    "withUnsafeBufferPointer(_:)",
                    "withUnsafeMutableBufferPointer(_:)",
                ]
            ),
            "_ArrayProtocol": Contract(
                refines: ["ExpressibleByArrayLiteral", "RangeReplaceableCollection"],
                requirements: [
                    "_Buffer",
                    "_baseAddressIfContiguous",
                    "_buffer",
                    "_owner",
                    "capacity",
                    "init(_:)",
                    "insert(_:at:)",
                    "remove(at:)",
                    "reserveCapacity(_:)",
                ]
            ),
            "_CVarArgAligned": Contract(
                refines: ["CVarArg"],
                requirements: [
                    "_cVarArgAlignment"
                ]
            ),
            "_CVarArgObject": Contract(
                refines: ["CVarArg"],
                requirements: [
                    "_cVarArgObject"
                ]
            ),
            "_CVarArgPassedAsDouble": Contract(
                refines: ["CVarArg"],
                requirements: [

                ]
            ),
            "_CustomPlaygroundQuickLookable": Contract(
                refines: [],
                requirements: [
                    "customPlaygroundQuickLook"
                ]
            ),
            "_DestructorSafeContainer": Contract(
                refines: [],
                requirements: [

                ]
            ),
            "_ExpressibleByBuiltinBooleanLiteral": Contract(
                refines: [],
                requirements: [
                    "init(_builtinBooleanLiteral:)"
                ]
            ),
            "_ExpressibleByBuiltinExtendedGraphemeClusterLiteral": Contract(
                refines: ["_ExpressibleByBuiltinUnicodeScalarLiteral"],
                requirements: [
                    "init(_builtinExtendedGraphemeClusterLiteral:utf8CodeUnitCount:isASCII:)"
                ]
            ),
            "_ExpressibleByBuiltinFloatLiteral": Contract(
                refines: [],
                requirements: [
                    "init(_builtinFloatLiteral:)"
                ]
            ),
            "_ExpressibleByBuiltinIntegerLiteral": Contract(
                refines: [],
                requirements: [
                    "init(_builtinIntegerLiteral:)"
                ]
            ),
            "_ExpressibleByBuiltinStringLiteral": Contract(
                refines: ["_ExpressibleByBuiltinExtendedGraphemeClusterLiteral"],
                requirements: [
                    "init(_builtinStringLiteral:utf8CodeUnitCount:isASCII:)"
                ]
            ),
            "_ExpressibleByBuiltinUnicodeScalarLiteral": Contract(
                refines: [],
                requirements: [
                    "init(_builtinUnicodeScalarLiteral:)"
                ]
            ),
            "_ExpressibleByColorLiteral": Contract(
                refines: [],
                requirements: [
                    "init(_colorLiteralRed:green:blue:alpha:)"
                ]
            ),
            "_ExpressibleByFileReferenceLiteral": Contract(
                refines: [],
                requirements: [
                    "init(fileReferenceLiteralResourceName:)"
                ]
            ),
            "_ExpressibleByImageLiteral": Contract(
                refines: [],
                requirements: [
                    "init(imageLiteralResourceName:)"
                ]
            ),
            "_HasContiguousBytes": Contract(
                refines: [],
                requirements: [
                    "_providesContiguousBytesNoCopy",
                    "withUnsafeBytes(_:)",
                ]
            ),
            "_HasCustomAnyHashableRepresentation": Contract(
                refines: [],
                requirements: [
                    "_toCustomAnyHashable()"
                ]
            ),
            "_HashTableDelegate": Contract(
                refines: [],
                requirements: [
                    "hashValue(at:)",
                    "moveEntry(from:to:)",
                ]
            ),
            "_NSSwiftValue": Contract(
                refines: ["AnyObject"],
                requirements: [
                    "init(_:)",
                    "null",
                    "value",
                ]
            ),
            "_ObjectiveCBridgeable": Contract(
                refines: [],
                requirements: [
                    "_ObjectiveCType",
                    "_bridgeToObjectiveC()",
                    "_conditionallyBridgeFromObjectiveC(_:result:)",
                    "_forceBridgeFromObjectiveC(_:result:)",
                    "_unconditionallyBridgeFromObjectiveC(_:)",
                ]
            ),
            "_Pointer": Contract(
                refines: ["BitwiseCopyable", "CustomDebugStringConvertible", "CustomReflectable", "Hashable", "Strideable"],
                requirements: [
                    "Distance",
                    "Pointee",
                    "_rawValue",
                    "init(_:)",
                ]
            ),
            "_StringElement": Contract(
                refines: [],
                requirements: [
                    "_fromUTF16CodeUnit(_:)",
                    "_toUTF16CodeUnit(_:)",
                ]
            ),
            "_SwiftNewtypeWrapper": Contract(
                refines: ["RawRepresentable", "_HasCustomAnyHashableRepresentation"],
                requirements: [

                ]
            ),
            "_UTFParser": Contract(
                refines: [],
                requirements: [
                    "Encoding",
                    "_buffer",
                    "_bufferedScalar(bitCount:)",
                    "_parseMultipleCodeUnits()",
                ]
            ),
            "_UnicodeEncoding": Contract(
                refines: [],
                requirements: [
                    "CodeUnit",
                    "EncodedScalar",
                    "ForwardParser",
                    "ReverseParser",
                    "_isScalar(_:)",
                    "decode(_:)",
                    "encode(_:)",
                    "encodedReplacementCharacter",
                    "transcode(_:from:)",
                ]
            ),
            "_UnicodeParser": Contract(
                refines: [],
                requirements: [
                    "Encoding",
                    "init()",
                    "parseScalar(from:)",
                ]
            ),
            "__DefaultCustomPlaygroundQuickLookable": Contract(
                refines: [],
                requirements: [
                    "_defaultCustomPlaygroundQuickLook"
                ]
            ),
        ]
    }
#endif
