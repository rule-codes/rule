#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `compound identifier` = Lint.Rule(
            .`compound identifier`,
            suppression: .next
        ) { source in
            guard !Lint.Rule.Scope.File.isManifest(source.path) else { return [] }
            return NamingCompoundVisitor(index: source.index, tree: source.tree).matches.map { match in
                let (name, values) = match.reason.message
                return Lint.Rule.Site(at: match.position, case: name, values)
            }
        }
    }

    internal func namingCompoundWords(_ text: Swift::Substring) -> [Swift::String] {
        var words: [Swift::String] = []
        var current = ""
        var previousLower = false
        for character in text {
            if !(character.isLetter || character.isNumber) {
                if !current.isEmpty { words.append(current) }
                current = ""
                previousLower = false
                continue
            }
            if character.isUppercase, previousLower, !current.isEmpty {
                words.append(current)
                current = ""
            }
            current.append(contentsOf: character.lowercased())
            previousLower = character.isLowercase || character.isNumber
        }
        if !current.isEmpty { words.append(current) }
        return words
    }

    internal func namingCompoundSpellsLiteral(_ name: Swift::String, in node: Syntax) -> Swift::Bool {
        let wanted = namingCompoundWords(Swift::Substring(name))
        guard wanted.count > 1 else { return false }
        for token in node.tokens(viewMode: .sourceAccurate) {
            guard case .stringSegment(let text) = token.tokenKind else { continue }
            for piece in text.split(whereSeparator: { $0.isWhitespace }) {
                let words = namingCompoundWords(piece)
                guard words.count >= wanted.count else { continue }
                for start in 0...(words.count - wanted.count) where Swift::Array(words[start..<start + wanted.count]) == wanted {
                    return true
                }
            }
        }
        return false
    }

    internal enum NamingCompoundReason {
        case function(Swift::String)
        case leading(Swift::String, word: Swift::String, sibling: Swift::String)
        case trailing(Swift::String, word: Swift::String, sibling: Swift::String)
        case repeats(Swift::String, word: Swift::String, owner: Swift::String)
    }

    private let namingCompoundBooleanPrefixes: [Swift::String] = [
        "is", "has", "should", "will", "did", "can", "must",
    ]

    private let namingCompoundSwiftNativeIdiomCitations: [Swift::String: Swift::String] = [
        "rawValue": "Swift.RawRepresentable.rawValue",
        "customMirror": "Swift.CustomReflectable.customMirror",
        "description": "Swift.CustomStringConvertible.description",
        "debugDescription": "Swift.CustomDebugStringConvertible.debugDescription",
        "hashValue": "Swift.Hashable.hashValue (deprecated but still applies)",
        "bitPattern": "Swift.UInt32.bitPattern / Swift.UInt64.bitPattern",
        "startIndex": "Swift.Collection.startIndex",
        "endIndex": "Swift.Collection.endIndex",
        "flatMap": "Swift.Optional.flatMap — canonical monadic-bind name",
        "compactMap": "Swift.Sequence.compactMap(_:) / Swift.Optional.compactMap(_:)",
        "forEach": "Swift.Sequence.forEach(_:)",
        "allSatisfy": "Swift.Sequence.allSatisfy(_:)",
        "withUnsafeBufferPointer":
            "Swift.Array.withUnsafeBufferPointer / Swift.Span.withUnsafeBufferPointer",
        "withUnsafeMutableBufferPointer":
            "Swift.Array.withUnsafeMutableBufferPointer / Swift.MutableSpan.withUnsafeMutableBufferPointer",
        "withContiguousStorageIfAvailable": "Swift.Sequence.withContiguousStorageIfAvailable",
        "withUnsafeMutablePointerToElements": "Swift.ManagedBuffer.withUnsafeMutablePointerToElements",
        "withUnsafeMutablePointerToHeader": "Swift.ManagedBuffer.withUnsafeMutablePointerToHeader",
        "withUnsafeMutablePointers": "Swift.ManagedBuffer.withUnsafeMutablePointers",
        "withCheckedContinuation": "Swift._Concurrency.withCheckedContinuation",
        "withTaskCancellationHandler": "Swift._Concurrency.withTaskCancellationHandler",
        "withUnsafeContinuation": "Swift._Concurrency.withUnsafeContinuation",
        "withUnsafePointer": "Swift.withUnsafePointer(to:_:)",
        "withUnsafeMutablePointer": "Swift.withUnsafeMutablePointer(to:_:)",
        "withUnsafeBytes": "Swift.withUnsafeBytes(of:_:)",
        "withUnsafeMutableBytes": "Swift.withUnsafeMutableBytes(of:_:)",
        "withUnsafeTemporaryAllocation": "Swift.withUnsafeTemporaryAllocation(byteCount:alignment:_:)",
        "withLock": "Synchronization.Mutex.withLock(_:) (SE-0433)",
        "mapError": "Swift.Result.mapError(_:)",
        "flatMapError": "Swift.Result.flatMapError(_:)",
        "mapKeys": "Swift.Dictionary.mapValues(_:) precedent (rule.codes counterpart)",
        "compactMapKeys": "Swift.Dictionary.compactMapValues(_:) precedent (rule.codes counterpart)",
        "uniqued": "swift-algorithms.uniqued() — Sequence/Collection deduplication",
        "span": "SE-0517 Span / MutableSpan — Swift.Array.span (canonical span getter)",
        "mutableSpan":
            "SE-0517 Span / MutableSpan — Swift.Array.mutableSpan (canonical mutable-span getter)",
        "withSpan": "SE-0517 Span scoped-access counterpart to the allowlisted `span` getter",
        "withMutableSpan":
            "SE-0517 MutableSpan scoped-access counterpart to the allowlisted `mutableSpan` getter",
        "removeAll": "Swift.Array.removeAll(keepingCapacity:)",
        "reserveCapacity": "Swift.Array.reserveCapacity(_:)",
        "withElement":
            "stdlib withX scoped-borrow family — 8 declaring packages across the fleet",
        "freeCapacity": "L1 container-family vocabulary — 4 declaring packages across the fleet",
        "callAsFunction": "SE-0253 — compiler-recognised callable-as-function informal protocol",
        "swapAt": "Swift.MutableCollection.swapAt(_:_:)",
        "storeBytes": "Swift.UnsafeMutableRawPointer.storeBytes(of:toByteOffset:as:)",
        "moveInitialize": "Swift.UnsafeMutablePointer.moveInitialize(from:count:)",
        "quotientAndRemainder": "Swift.BinaryInteger.quotientAndRemainder(dividingBy:)",
        "underestimatedCount": "Swift.Sequence.underestimatedCount",
    ]

    private let namingCompoundProtocolWitnessMethodCitations: [Swift::String: (citation: Swift::String, conformanceGated: Swift::Bool)] = [
        "encodeAtomicRepresentation": (
            "Swift.AtomicRepresentable.encodeAtomicRepresentation(_:)", true
        ),
        "decodeAtomicRepresentation": (
            "Swift.AtomicRepresentable.decodeAtomicRepresentation(_:)", true
        ),
        "makeIterator": ("Swift.Sequence.makeIterator()", true),
        "makeAsyncIterator": ("Swift.AsyncSequence.makeAsyncIterator()", false),
        "allCases": ("Swift.CaseIterable.allCases", false),
        "appendInterpolation": ("Swift.StringInterpolationProtocol.appendInterpolation", false),
        "appendLiteral": ("Swift.StringInterpolationProtocol.appendLiteral(_:)", false),
        "unownedExecutor": ("Swift.Actor.unownedExecutor", false),
        "asUnownedSerialExecutor": ("Swift.SerialExecutor.asUnownedSerialExecutor()", false),
        "asUnownedTaskExecutor": ("Swift.TaskExecutor.asUnownedTaskExecutor()", false),
        "customDumpMirror": ("CustomDump.CustomDumpReflectable.customDumpMirror", false),
        "customDumpDescription": ("CustomDump.CustomDumpStringConvertible.customDumpDescription", false),
        "errorDescription": ("Foundation.LocalizedError.errorDescription", false),
        "failureReason": ("Foundation.LocalizedError.failureReason", false),
        "recoverySuggestion": ("Foundation.LocalizedError.recoverySuggestion", false),
        "underestimatedCount": ("Swift.Sequence.underestimatedCount", false),
        "popLast": ("Swift.RangeReplaceableCollection.popLast() — drop-in stdlib vocabulary", true),
        "removeValue": ("Swift.Dictionary.removeValue(forKey:) — drop-in stdlib vocabulary", true),
        "removeFirst": ("Swift.RangeReplaceableCollection.removeFirst() — drop-in stdlib vocabulary", true),
        "liveValue": ("Dependency.Key.liveValue (swift-dependency)", true),
        "testValue": ("Dependency.Key.testValue (swift-dependency)", true),
        "previewValue": ("Dependency.Key.previewValue (swift-dependency)", true),
        "transferRepresentation": ("CoreTransferable.Transferable.transferRepresentation", true),
        "displayName": ("Identity.OAuth.Provider.displayName", true),
        "requiresTokenStorage": ("Identity.OAuth.Provider.requiresTokenStorage", true),
        "supportsRefresh": ("Identity.OAuth.Provider.supportsRefresh", true),
        "authorizationURL": ("Identity.OAuth.Provider.authorizationURL(state:redirectURI:)", false),
        "exchangeCode": ("Identity.OAuth.Provider.exchangeCode(_:redirectURI:)", false),
        "getUserInfo": ("Identity.OAuth.Provider.getUserInfo(accessToken:)", false),
        "refreshToken": ("Identity.OAuth.Provider.refreshToken(_:)", false),
        "nextSpan":
            (
                "Sequence.Iterator.`Protocol`.nextSpan(maximumCount:) — rule.codes span-based iterator primitive aligned with Swift.IteratorProtocol vocabulary",
                true
            ),
        "removeAll":
            (
                "Swift.RangeReplaceableCollection.removeAll() / Swift.Sequence.removeAll(where:) / Sequence.`Clearable`.removeAll()",
                true
            ),
        "removeLast":
            (
                "Swift.RangeReplaceableCollection.removeLast() / Swift.Array.removeLast() / Collection.Remove.Last.removeLast(_:) — drop-in stdlib replacement vocabulary",
                true
            ),
    ]

    private let namingCompoundDependencyRequirements: [Swift::String: Swift::Set<Swift::String>] = [
        "Connection": ["fetchAll"],
        "Database": ["withRollback"],
    ]

    private let namingCompoundPropertyWrapperMembers: Swift::Set<Swift::String> = ["wrappedValue", "projectedValue"]

    private func namingCompoundIsPropertyWrapper(_ node: Syntax, named name: Swift::String?) -> Swift::Bool {
        guard let declaration = Lint.Scope.Declaration.nominal(node) else { return false }
        if let name, declaration.name.text != name { return false }
        let attributed = declaration.attributes.contains {
            $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "propertyWrapper"
        }
        return attributed || namingCompoundInitializesWrappedValue(declaration.memberBlock)
    }

    private func namingCompoundInitializesWrappedValue(_ members: MemberBlockSyntax) -> Swift::Bool {
        members.members.contains { member in
            member.decl.as(InitializerDeclSyntax.self)?.signature.parameterClause.parameters.first?.firstName.text
                == "wrappedValue"
        }
    }

    private let namingCompoundUnnamedRequirementProtocols: Swift::Set<Swift::String> = [
        "Sendable", "Equatable", "Hashable", "Comparable", "Codable", "Encodable", "Decodable", "BitwiseCopyable",
        "Copyable", "Escapable", "Error", "Identifiable", "CustomStringConvertible", "CustomDebugStringConvertible",
    ]

    internal struct NamingCompoundVisitor {
        let index: Lint.Source.Index
        var matches: [(position: AbsolutePosition, reason: NamingCompoundReason)] = []

        init(index: Lint.Source.Index, tree: SourceFileSyntax) {
            self.index = index
            Lint.Syntax.walk(in: tree) { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    check(function)
                } else if let variable = node.as(VariableDeclSyntax.self) {
                    check(variable)
                }
                return .visitChildren
            }
        }
    }

    extension NamingCompoundReason {

        var message: (name: Swift::String, values: [Swift::String: Swift::String]) {
            switch self {
            case .function(let name): ("function", ["name": name])
            case .leading(let name, let word, let sibling): ("leading", ["name": name, "word": word, "sibling": sibling])
            case .trailing(let name, let word, let sibling): ("trailing", ["name": name, "word": word, "sibling": sibling])
            case .repeats(let name, let word, let owner): ("repeats", ["name": name, "word": word, "owner": owner])
            }
        }
    }

    extension NamingCompoundVisitor {

        private func isWitness(_ name: Swift::String, _ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if let decl = candidate.as(ExtensionDeclSyntax.self) {
                    let conformances = Naming.Visitor.inheritanceLeaves(decl.inheritanceClause)
                    if conformances.contains(where: { !namingCompoundUnnamedRequirementProtocols.contains($0) }) {
                        return true
                    }
                    return witnesses(name, on: decl.extendedType.trimmedDescription)
                }
                if let decl = Lint.Scope.Declaration.nominal(candidate) { return witnesses(name, on: decl.name.text) }
                if let contract = candidate.as(ProtocolDeclSyntax.self) {
                    return isMetFromOutside(name, requiredBy: contract.name.text)
                }
                current = candidate.parent
            }
            return false
        }

        private func isMetFromOutside(_ name: Swift::String, requiredBy contract: Swift::String) -> Swift::Bool {
            index.conformances.keys.contains { type in
                index.kinds[type] == nil && index.members[type]?.contains(name) != true
                    && index.protocols(reachableFrom: type).contains(contract)
            }
        }

        private func witnesses(_ name: Swift::String, on type: Swift::String) -> Swift::Bool {
            index.witnesses(requirement: name, on: type)
                || index.protocols(reachableFrom: type).contains {
                    namingCompoundDependencyRequirements[$0]?.contains(name) ?? false
                }
        }

        private mutating func check(_ node: FunctionDeclSyntax) {
            let visibility = Lint.Visibility.effective(of: Syntax(node))
            guard visibility == .public || visibility == .package else {
                return
            }
            if isInsideFunctionLikeContext(Syntax(node)) {
                return
            }
            if Naming.isBackticked(node.name) {
                return
            }
            if Naming.isTestScaffolding(Syntax(node), attributes: node.attributes) {
                return
            }
            let name = node.name.text
            if name == "visitPost",
                node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.override) })
            {
                return
            }
            guard isCompoundIdentifier(name) else {
                return
            }
            if Naming.Build.methods.contains(name) {
                return
            }
            if let entry = namingCompoundProtocolWitnessMethodCitations[name] {
                if !entry.conformanceGated {
                    return
                }
                let conformances = Naming.conformances(Syntax(node))
                if !conformances.isEmpty {
                    return
                }
            }
            if isWitness(name, Syntax(node)) {
                return
            }
            if Naming.Standard.functions.contains(name), extendsSwiftType(Syntax(node)) || conformsToStandard(Syntax(node)) {
                return
            }
            if let body = node.body, namingCompoundSpellsLiteral(name, in: Syntax(body)) {
                return
            }
            emit(.function(name), at: node.name.positionAfterSkippingLeadingTrivia)
        }

        private mutating func check(_ node: VariableDeclSyntax) {
            let visibility = Lint.Visibility.effective(of: Syntax(node))
            guard visibility == .public || visibility == .package else {
                return
            }
            if isInsideFunctionLikeContext(Syntax(node)) {
                return
            }
            if Naming.isTestScaffolding(Syntax(node), attributes: node.attributes) {
                return
            }
            for binding in node.bindings {
                guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else {
                    continue
                }
                if Naming.isBackticked(pattern.identifier) {
                    continue
                }
                let name = pattern.identifier.text
                guard isCompoundIdentifier(name) else {
                    continue
                }
                if let entry = namingCompoundProtocolWitnessMethodCitations[name] {
                    if !entry.conformanceGated {
                        continue
                    }
                    if !Naming.conformances(Syntax(node)).isEmpty {
                        continue
                    }
                }
                if isWitness(name, Syntax(node)) {
                    continue
                }
                if namingCompoundPropertyWrapperMembers.contains(name), isInsidePropertyWrapper(Syntax(node)) {
                    continue
                }
                if let accessors = binding.accessorBlock, namingCompoundSpellsLiteral(name, in: Syntax(accessors)) {
                    continue
                }
                if let initializer = binding.initializer, namingCompoundSpellsLiteral(name, in: Syntax(initializer)) {
                    continue
                }
                guard let reason = family(of: name, Syntax(node)) else {
                    continue
                }
                emit(reason, at: pattern.identifier.positionAfterSkippingLeadingTrivia)
            }
        }

        private func isInsidePropertyWrapper(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if let decl = candidate.as(ExtensionDeclSyntax.self) {
                    let extended = decl.extendedType.trimmedDescription
                    let name = extended.split(separator: ".").last.map(Swift::String.init) ?? extended
                    return candidate.root.tokens(viewMode: .sourceAccurate).contains { token in
                        guard token.text == name, let parent = token.parent else { return false }
                        return namingCompoundIsPropertyWrapper(parent, named: name)
                    }
                }
                if Lint.Scope.Declaration.type(candidate) != nil {
                    return namingCompoundIsPropertyWrapper(candidate, named: nil)
                }
                current = candidate.parent
            }
            return false
        }

        private func conformsToStandard(_ node: Syntax) -> Swift::Bool {
            guard let owner = Lint.Source.Index.owner(of: node) else { return false }
            return index.protocols(reachableFrom: owner).contains {
                Naming.Witness.standard[$0] != nil && !namingCompoundUnnamedRequirementProtocols.contains($0)
            }
        }

        private func extendsSwiftType(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if let decl = candidate.as(ExtensionDeclSyntax.self) {
                    let type = decl.extendedType.trimmedDescription
                    return type.hasPrefix("Swift::") || type.hasPrefix("Swift.")
                }
                current = candidate.parent
            }
            return false
        }

        private func family(of name: Swift::String, _ node: Syntax) -> NamingCompoundReason? {
            guard let owner = Lint.Source.Index.owner(of: node) else { return nil }
            let words = Lint.Syntax.Identifier.words(of: name)
            guard let leading = words.first, let trailing = words.last else { return nil }
            let siblings = index.siblings(of: node, named: name).filter { !hasBooleanPrefix($0) }.sorted().map {
                (name: $0, words: Lint.Syntax.Identifier.words(of: $0))
            }
            if leading != "not", let sibling = siblings.first(where: { $0.words.first == leading }) {
                return .leading(name, word: leading, sibling: sibling.name)
            }
            if let sibling = siblings.first(where: { $0.words.count > 1 && $0.words.last == trailing }) {
                return .trailing(name, word: trailing, sibling: sibling.name)
            }
            let ownerWords = Swift::Set(owner.split(separator: ".").flatMap { Lint.Syntax.Identifier.words(of: Swift::String($0)) })
            if let word = words.first(where: ownerWords.contains) {
                return .repeats(name, word: word, owner: owner)
            }
            return nil
        }

        private func isInsideFunctionLikeContext(_ node: Syntax) -> Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if Lint.Scope.Declaration.isCallable(candidate) || namingIsShorthandGetterAccessorBlock(candidate)
                    || candidate.is(ClosureExprSyntax.self)
                {
                    return true
                }
                if candidate.asProtocol((any DeclGroupSyntax).self) != nil { return false }
                current = candidate.parent
            }
            return false
        }

        private func hasBooleanPrefix(_ name: Swift::String) -> Swift::Bool {
            namingCompoundBooleanPrefixes.contains { prefix in
                name.hasPrefix(prefix) && name.dropFirst(prefix.count).first?.isUppercase == true
            }
        }

        private func isBrand(_ name: Swift::String) -> Swift::Bool {
            guard let first = name.first else { return false }
            return namingCompoundTypeBrandTokenCitations[first.uppercased() + name.dropFirst()] != nil
        }

        private func isCompoundIdentifier(_ name: Swift::String) -> Bool {
            guard namingCompoundSwiftNativeIdiomCitations[name] == nil else {
                return false
            }
            if hasBooleanPrefix(name) || isBrand(name) {
                return false
            }
            var sawLowercase = false
            var sawUppercaseAfterLowercase = false
            for (offset, character) in name.enumerated() {
                if offset == 0 {
                    guard character.isLowercase else {
                        return false
                    }
                    sawLowercase = true
                    continue
                }
                if character.isUppercase, sawLowercase {
                    sawUppercaseAfterLowercase = true
                    break
                }
                if character.isLowercase || character.isNumber || character == "_" {
                    continue
                }
                return false
            }
            return sawUppercaseAfterLowercase
        }

        private mutating func emit(_ reason: NamingCompoundReason, at position: AbsolutePosition) {
            matches.append((position, reason))
        }
    }
#endif
