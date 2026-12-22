public import Lint
internal import Lint_Rule_Scope
internal import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `raw concept` = Lint.Rule(
        id: "raw concept",
        default: .warning,
        suppression: .both,
        controls: [
            .init(
                id: "raw concept parameter",
                source: "public func read(path: String) {}",
                path: "Sources/Ledger/Read.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw concept property and optional",
                source: "public struct Entry {\n    public var path: Swift.String?\n    public let directory: String\n}",
                path: "Sources/Ledger/Entry.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "raw concept initializer, by internal name",
                source: "public struct Entry {\n    public init(at path: String) {}\n}",
                path: "Sources/Ledger/Entry.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw concept whole words at the end of a name",
                source: "public struct Entry {\n    public var documentationURL: String\n    public var originalPath: String\n"
                    + "    public var modificationDate: String\n    public var fileName: String\n    public var counterpartyIBAN: String\n}",
                path: "Sources/Ledger/Entry.swift",
                expectation: .findings(5)
            ),
            .init(
                id: "raw concept a word inside another or not at the end",
                source: "public struct Entry {\n    public var onHashChange: String\n    public var hashAlgorithm: String\n    public var shadowed: String\n"
                    + "    public var allocation: String\n    public var direction: String\n    public var pathStyle: String\n}",
                path: "Sources/Ledger/Entry.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept a port as a number",
                source: "public func connect(port: Int) {}\npublic func listen(localPort: UInt16?) {}\nfunc ended(exitStatus: Int32) {}",
                path: "Sources/Ledger/Connect.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "raw concept a number that isn't a port",
                source: "public func read(path: Int, count: Int) {}",
                path: "Sources/Ledger/Read.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept owner's type",
                source: "public func read(path: File.Path) {}",
                path: "Sources/Ledger/Read.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept not public",
                source: "func read(path: String) {}\npublic struct Entry {\n    let path: String\n    private var commit: String\n}",
                path: "Sources/Ledger/Read.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "raw concept local",
                source: "func read() {\n    let path: String = \"a\"\n    print(path)\n}",
                path: "Sources/Ledger/Local.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept leaf target",
                source: "public struct Row {\n    public var path: String\n}",
                path: "Sources/Ledger SQL/Row.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept test",
                source: "public func read(path: String) {}",
                path: "Tests/Ledger Tests/Read.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept free text by its declaration",
                source: "extension Diagnostic {\n    public struct File {\n        public let filename: String?\n"
                    + "        public init(filename: String? = nil) {}\n    }\n}\n"
                    + "extension WHATWG.HTML.Download {\n    public struct Attribute {\n        public init(_ filename: String) {}\n    }\n}\n"
                    + "extension MCP.Server {\n    public init(version: String) {}\n}",
                path: "Sources/Ledger/Free.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept a file as an engine names it",
                source: "extension Rule.Source.Repair {\n    package struct Evidence {\n        package let file: Swift.String\n"
                    + "        package init(file: Swift.String) {}\n    }\n}\n"
                    + "extension Rule.Source.Repair.Proposal {\n    package struct Edit {\n        package let path: Swift.String\n    }\n}",
                path: "Sources/Ledger/Evidence.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept the compiler's own text for a source file",
                source: "extension Source {\n    public struct Location {\n        internal let path: String?\n"
                    + "        public init(fileID: String, filePath: String? = nil) {}\n    }\n}\n"
                    + "extension Source.Manager {\n    public mutating func register(fileID: String, filePath: String) {}\n}",
                path: "Sources/Ledger/Location.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept a source file's path on another declaration",
                source: "extension Ledger {\n    public struct Location {\n        public init(filePath: String) {}\n    }\n}",
                path: "Sources/Ledger/Location.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw concept a free text name on another declaration",
                source: "extension Ledger {\n    public struct File {\n        public let filename: String?\n    }\n}",
                path: "Sources/Ledger/Other.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "raw concept a code block's programming language",
                source: "extension Code.Block {\n    public struct Input {\n        public let language: String?\n"
                    + "        public init(language: String?) {}\n    }\n}",
                path: "Sources/Ledger/Input.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept a human language",
                source: "public struct Entry {\n    public let language: String?\n    public init(language: String?) {}\n}",
                path: "Sources/Ledger/Entry.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "raw concept a path of keys or names, as a list",
                source: "static func path(_ key: String, _ path: [String]) -> [String] { [key] + path }",
                path: "Sources/Ledger/Error.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept a declaration's path in its module",
                source: "extension Interfaces {\n    mutating func emitted(module: String, path: String) -> Bool { true }\n"
                    + "    static func split(_ path: String) -> String.Index? { nil }\n}",
                path: "Sources/Ledger/Interfaces.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept a declaration path and a JSON path by their names",
                source: "public struct Entry {\n    public var symbolPath: String\n    public var jsonPath: String?\n}\n"
                    + "extension JSON {\n    public struct Path {\n        public init(_ path: String) {}\n    }\n}\n"
                    + "public struct Symbol {\n    public let path: String\n}",
                path: "Sources/Ledger/Entry.swift",
                expectation: .clean
            ),
            .init(
                id: "raw concept file paths beside a JSON or symbol type",
                source: "extension JSON.File {\n    public init(path: String) {}\n}\n"
                    + "extension Symbol.Graph {\n    public init(path: String) {}\n    public func add(files: Int, paths: [String]) {}\n}\n"
                    + "extension Glob.Error {\n    init(from error: Directory.Error, path: String) {}\n}\n"
                    + "public struct List {\n    public var directory: [String]\n    public var filePath: [String]\n}",
                path: "Sources/Ledger/File.swift",
                expectation: .findings(5)
            ),
            .init(
                id: "raw concept call-site default",
                source: "public func expect(filePath: String = #filePath) {}",
                path: "Sources/Ledger/Expect.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !Rule::Rule.Concept.isLeaf(source.file.name.path) else { return [] }
            var sites: [(node: Syntax, name: Swift::String, type: TypeSyntax, others: [Swift::String])] = []
            Lint.Syntax.walk(in: source.tree) { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    sites += rawConceptParameters(function.signature.parameterClause)
                } else if let initializer = node.as(InitializerDeclSyntax.self) {
                    sites += rawConceptParameters(initializer.signature.parameterClause)
                } else if let variable = node.as(VariableDeclSyntax.self), variable.parent?.is(MemberBlockItemSyntax.self) == true {
                    for binding in variable.bindings {
                        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                            let type = binding.typeAnnotation?.type
                        else { continue }
                        sites.append((Syntax(binding), name, type, []))
                    }
                }
                return .visitChildren
            }
            let interfaces = Swift::Set(
                sites.filter { $0.name == "path" && $0.others.contains("module") }.map { rawConceptDeclaration(around: $0.node) }
            )
            return sites.compactMap { site in
                let declaration = rawConceptDeclaration(around: site.node)
                guard !Rule::Rule.Concept.text.contains("\(declaration).\(site.name)") else { return nil }
                return rawConceptOwner(name: site.name, type: site.type, in: declaration, besideModule: interfaces.contains(declaration)).map { owner in
                    source.record(
                        at: site.node,
                        severity: severity,
                        identifier: "raw concept",
                        message: "[raw concept]: `\(site.name)` is a raw value in a signature or a stored property, and \(owner) "
                            + "owns what it holds. Fix: take \(owner), converting at the leaf. A path inside a repository, written "
                            + "with / on every platform, is a Git.Path. If it is something else, as a URL's path is, suppress this "
                            + "with a reason."
                    )
                }
            }
        }
    )
}

private func rawConceptParameters(
    _ clause: FunctionParameterClauseSyntax
) -> [(node: Syntax, name: Swift::String, type: TypeSyntax, others: [Swift::String])] {
    let names = clause.parameters.map { ($0.secondName ?? $0.firstName).text }
    return zip(clause.parameters, names).compactMap { parameter, name in
        guard parameter.defaultValue?.value.is(MacroExpansionExprSyntax.self) != true else { return nil }
        return (Syntax(parameter), name, parameter.type, names)
    }
}

private func rawConceptDeclaration(around node: Syntax) -> Swift::String {
    var names: [Swift::String] = []
    var current = node.parent
    while let node = current {
        if let decl = node.as(ExtensionDeclSyntax.self) {
            names.append(decl.extendedType.trimmedDescription)
        } else if let decl = node.as(StructDeclSyntax.self) {
            names.append(decl.name.text)
        } else if let decl = node.as(ClassDeclSyntax.self) {
            names.append(decl.name.text)
        } else if let decl = node.as(EnumDeclSyntax.self) {
            names.append(decl.name.text)
        } else if let decl = node.as(ActorDeclSyntax.self) {
            names.append(decl.name.text)
        }
        current = node.parent
    }
    return names.reversed().joined(separator: ".")
}

private func rawConceptOwner(
    name: Swift::String,
    type: TypeSyntax,
    in declaration: Swift::String,
    besideModule: Swift::Bool
) -> Swift::String? {
    if rawConceptIsRaw(type) {
        if Rule::Rule.Concept.isNamePath(name, isList: rawConceptIsList(type), in: declaration, besideModule: besideModule) { return nil }
        let owner = Rule::Rule.Concept.owner(of: name)
        if owner == Rule::Rule.Concept.values["language"], Rule::Rule.Concept.isCodeBlock(declaration) { return nil }
        return owner
    }
    if rawConceptIsNumber(type) { return Rule::Rule.Concept.owner(of: name, in: Rule::Rule.Concept.numbers) }
    return nil
}

private func rawConceptIsNumber(_ type: TypeSyntax) -> Swift::Bool {
    if let optional = type.as(OptionalTypeSyntax.self) { return rawConceptIsNumber(optional.wrappedType) }
    return ["Int", "Swift.Int", "Swift::Int", "Int32", "Swift.Int32", "Swift::Int32", "UInt16", "Swift.UInt16", "Swift::UInt16"]
        .contains(type.trimmedDescription)
}

private func rawConceptIsList(_ type: TypeSyntax) -> Swift::Bool {
    if let optional = type.as(OptionalTypeSyntax.self) { return rawConceptIsList(optional.wrappedType) }
    return type.is(ArrayTypeSyntax.self)
}

private func rawConceptIsRaw(_ type: TypeSyntax) -> Swift::Bool {
    if let optional = type.as(OptionalTypeSyntax.self) { return rawConceptIsRaw(optional.wrappedType) }
    if let array = type.as(ArrayTypeSyntax.self) { return rawConceptIsRaw(array.element) }
    return ["String", "Swift.String", "Swift::String", "Substring", "Swift.Substring"].contains(type.trimmedDescription)
}
