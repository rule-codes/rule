internal import File_System
internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax
internal import Synchronization

extension Naming {
    /// The declarations of a file that satisfy a requirement of a protocol: each keeps the requirement's spelling
    /// and types (Coen, 4 December 2026, on rule-codes/Issues#102).
    ///
    /// A member of a type or an extension is a witness when its type conforms to a protocol, in that declaration or
    /// in another declaration of the type in the same file, and the protocol, or a protocol it refines, has a
    /// requirement of the member's kind, name and argument labels: `var startIndex` for `Collection`,
    /// `init(literalCapacity:interpolationCount:)` for `StringInterpolationProtocol`, `func format(_:)` for a
    /// protocol of the package with that requirement. A nested type or a typealias is a witness when it has the
    /// name of an associated type. The protocols known are the standard library's (`Naming.Witness.standard`),
    /// those of the package being linted, read from its `Sources`, and those of the file. A protocol of another
    /// package is not known, and its witnesses are judged as before.
    internal enum Witness {}
}

extension Naming.Witness {
    /// A protocol: the protocols it refines, by path as written, and the keys of its requirements.
    internal struct Contract: Sendable {
        let refines: [Swift::String]
        let requirements: Swift::Set<Swift::String>

        init(refines: [Swift::String], requirements: Swift::Set<Swift::String>) {
            self.refines = refines
            self.requirements = requirements
        }
    }

    /// The head of each witness in the file `source`, from its first token to its body, member block or accessors.
    internal static func spans(
        in source: borrowing Lint.Source.Parsed
    ) -> [(start: SourceLocation, end: SourceLocation)] {
        var known = Lint.Scope.File.root(of: source).map(package(root:)) ?? [:]
        for (path, value) in protocols(in: source.tree) { known[path] = value }
        let census = Census(viewMode: .sourceAccurate)
        census.walk(source.tree)
        guard !census.conformances.isEmpty else { return [] }
        let finder = Finder(conformances: census.conformances, known: known)
        finder.walk(source.tree)
        let converter = source.converter
        return finder.spans.map { span in
            (converter.location(for: span.lowerBound), converter.location(for: span.upperBound))
        }
    }
}

extension Naming.Witness {
    /// A type's path as a protocol or a conformance names it: without module selectors, backticks, generic
    /// arguments or spaces. `Formatter::Formatter.`Protocol`<Int>` is `Formatter.Protocol`.
    internal static func path(_ text: Swift::String) -> Swift::String {
        var out = ""
        var depth = 0
        for character in text where character != "`" && !character.isWhitespace {
            if character == "<" { depth += 1; continue }
            if character == ">" { depth -= 1; continue }
            if depth == 0 { out.append(character) }
        }
        return out.split(separator: ".").map { component in
            let parts = component.split(separator: ":", omittingEmptySubsequences: true)
            return Swift::String(parts.last ?? component)
        }.joined(separator: ".")
    }

    /// The protocols an inheritance clause names, by path: each member of a composition, but no suppressed
    /// conformance such as `~Copyable`.
    internal static func paths(_ clause: InheritanceClauseSyntax?) -> [Swift::String] {
        guard let clause else { return [] }
        return clause.inheritedTypes.flatMap { inherited in
            inherited.type.trimmedDescription.split(separator: "&").map { Swift::String($0) }
        }
        .filter { !$0.trimmingPrefix(while: \.isWhitespace).hasPrefix("~") }
        .map(path)
    }

    /// The name a declaration declares, without backticks.
    private static func spelling(_ token: TokenSyntax) -> Swift::String {
        token.text.filter { $0 != "`" }
    }

    private static func isOperator(_ token: TokenSyntax) -> Swift::Bool {
        switch token.tokenKind {
        case .binaryOperator, .prefixOperator, .postfixOperator: true
        default: false
        }
    }

    /// The key a declaration is matched by: its kind and name, and for a function, initializer or subscript its
    /// argument labels (`index(after:)`, `init(rawValue:)`, `subscript(_:)`); an operator's arguments have no
    /// labels.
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
        if let type = decl.as(StructDeclSyntax.self) { return spelling(type.name) }
        if let type = decl.as(EnumDeclSyntax.self) { return spelling(type.name) }
        if let type = decl.as(ClassDeclSyntax.self) { return spelling(type.name) }
        if let type = decl.as(ActorDeclSyntax.self) { return spelling(type.name) }
        return nil
    }

    /// The declarations of a member block, those inside `#if` clauses included.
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
    /// The protocols a file declares, by path: the names of the types and extensions that enclose each, and its own.
    internal static func protocols(in tree: SourceFileSyntax) -> [Swift::String: Contract] {
        let collector = Collector(viewMode: .sourceAccurate)
        collector.walk(tree)
        return collector.protocols
    }

    private static let cache = Mutex<[Swift::String: [Swift::String: Contract]]>([:])

    /// The protocols the package at `root` declares in its `Sources`, read once per root.
    internal static func package(root: Swift::String) -> [Swift::String: Contract] {
        if let hit = cache.withLock({ $0[root] }) { return hit }
        var found: [Swift::String: Contract] = [:]
        if let directory = try? File.Directory(validating: root + "/Sources") {
            for file in Lint.Scope.File.swiftFiles(under: directory) {
                guard let text = Lint.Scope.File.text(at: file), text.contains("protocol") else { continue }
                for (path, value) in protocols(in: Parser.parse(source: text)) { found[path] = value }
            }
        }
        cache.withLock { $0[root] = found }
        return found
    }

    /// The protocols that `path` may name: the one of that path, else those whose path ends in it or in which it
    /// ends.
    internal static func resolve(
        _ path: Swift::String,
        in known: [Swift::String: Contract]
    ) -> [Contract] {
        if let exact = known[path] ?? standard[path] { return [exact] }
        let suffix = "." + path
        return (known.merging(standard) { own, _ in own }).compactMap { candidate, value in
            candidate.hasSuffix(suffix) || path.hasSuffix("." + candidate) ? value : nil
        }
    }

    /// The requirements of the protocols `paths` name and of every protocol they refine.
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
    /// Every protocol a file declares.
    internal final class Collector: SyntaxVisitor {
        var protocols: [Swift::String: Contract] = [:]

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            var names = [Naming.Witness.path(node.name.text)]
            var current = node.parent
            while let candidate = current {
                if let ext = candidate.as(ExtensionDeclSyntax.self) {
                    names.append(Naming.Witness.path(ext.extendedType.trimmedDescription))
                } else if let group = candidate.asProtocol((any NamedDeclSyntax).self) {
                    names.append(Naming.Witness.path(group.name.text))
                }
                current = candidate.parent
            }
            let requirements = Naming.Witness.members(node.memberBlock).compactMap(Naming.Witness.key)
            protocols[names.reversed().joined(separator: ".")] = Contract(
                refines: Naming.Witness.paths(node.inheritanceClause),
                requirements: Swift::Set(requirements)
            )
            return .skipChildren
        }
    }

    /// The protocols each type of a file conforms to, by the last name of the type, gathered from its declaration
    /// and every extension of it in the file.
    internal final class Census: SyntaxVisitor {
        var conformances: [Swift::String: [Swift::String]] = [:]

        private func add(_ name: Swift::String, _ clause: InheritanceClauseSyntax?) {
            let paths = Naming.Witness.paths(clause)
            guard !paths.isEmpty else { return }
            let leaf = Naming.Witness.path(name).split(separator: ".").last.map(Swift::String.init) ?? name
            conformances[leaf, default: []].append(contentsOf: paths)
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            add(node.name.text, node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            add(node.name.text, node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            add(node.name.text, node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
            add(node.name.text, node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            add(node.extendedType.trimmedDescription, node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            .skipChildren
        }
    }

    /// The witnesses among the members of each type and extension.
    internal final class Finder: SyntaxVisitor {
        let conformances: [Swift::String: [Swift::String]]
        let known: [Swift::String: Contract]
        var spans: [Range<AbsolutePosition>] = []
        private var cache: [Swift::String: Swift::Set<Swift::String>] = [:]

        init(conformances: [Swift::String: [Swift::String]], known: [Swift::String: Contract]) {
            self.conformances = conformances
            self.known = known
            super.init(viewMode: .sourceAccurate)
        }

        private func requirements(of name: Swift::String) -> Swift::Set<Swift::String> {
            let leaf = Naming.Witness.path(name).split(separator: ".").last.map(Swift::String.init) ?? name
            if let hit = cache[leaf] { return hit }
            let found = Naming.Witness.requirements(of: conformances[leaf] ?? [], in: known)
            cache[leaf] = found
            return found
        }

        private func check(_ owner: Swift::String, _ block: MemberBlockSyntax) {
            let requirements = requirements(of: owner)
            guard !requirements.isEmpty else { return }
            for member in Naming.Witness.members(block) {
                guard let key = Naming.Witness.key(member), requirements.contains(key) else { continue }
                spans.append(member.positionAfterSkippingLeadingTrivia..<Self.head(member))
            }
        }

        /// Where the head of a declaration ends: at its body, member block or accessors, or at its end.
        static func head(_ decl: DeclSyntax) -> AbsolutePosition {
            if let function = decl.as(FunctionDeclSyntax.self), let body = function.body { return body.position }
            if let initializer = decl.as(InitializerDeclSyntax.self), let body = initializer.body { return body.position }
            if let subscriptDecl = decl.as(SubscriptDeclSyntax.self), let accessors = subscriptDecl.accessorBlock {
                return accessors.position
            }
            if let variable = decl.as(VariableDeclSyntax.self), let accessors = variable.bindings.first?.accessorBlock {
                return accessors.position
            }
            if let group = decl.asProtocol((any DeclGroupSyntax).self) { return group.memberBlock.position }
            return decl.endPositionBeforeTrailingTrivia
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.extendedType.trimmedDescription, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            .skipChildren
        }
    }
}
