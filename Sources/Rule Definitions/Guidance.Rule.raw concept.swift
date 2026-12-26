#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `raw concept`: Self {
            Self(
                "raw concept",
                statement: "a raw value in a signature or a stored property has an owner for what it holds.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "raw value",
                        "`‹name›` is a raw value in a signature or a stored property, and ‹owner› owns what it holds. Fix: take "
                            + "‹owner›, converting at the leaf. A path inside a repository, written with / on every platform, is a "
                            + "Git.Path. If it is something else, as a URL's path is, suppress this with a reason."
                    )
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "parameters and stored properties that hold a string or a number under a name that has an owner; "
                        + "leaf targets, local variables, listed free text and the stored properties of a `Words` target are passed over, and in a fork a declaration the upstream has "
                        + "unchanged",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "parameter",
                        at: "Sources/Ledger/Read.swift",
                        "public func read(path: String) {}"
                    ),
                    .breach(
                        "property and optional",
                        at: "Sources/Ledger/Entry.swift",
                        count: 2,
                        "public struct Entry {\n    public var path: Swift.String?\n    public let directory: String\n}"
                    ),
                    .breach(
                        "initializer, by internal name",
                        at: "Sources/Ledger/Entry.swift",
                        "public struct Entry {\n    public init(at path: String) {}\n}"
                    ),
                    .breach(
                        "whole words at the end of a name",
                        at: "Sources/Ledger/Entry.swift",
                        count: 5,
                        "public struct Entry {\n    public var documentationURL: String\n    public var originalPath: String\n"
                            + "    public var modificationDate: String\n    public var fileName: String\n    public var counterpartyIBAN: String\n}"
                    ),
                    .passes(
                        "a word inside another or not at the end",
                        at: "Sources/Ledger/Entry.swift",
                        "public struct Entry {\n    public var onHashChange: String\n    public var hashAlgorithm: String\n"
                            + "    public var shadowed: String\n"
                            + "    public var allocation: String\n    public var direction: String\n    public var pathStyle: String\n}"
                    ),
                    .breach(
                        "a port as a number",
                        at: "Sources/Ledger/Connect.swift",
                        count: 3,
                        "public func connect(port: Int) {}\npublic func listen(localPort: UInt16?) {}\nfunc ended(exitStatus: Int32) {}"
                    ),
                    .passes(
                        "a number that isn't a port",
                        at: "Sources/Ledger/Read.swift",
                        "public func read(path: Int, count: Int) {}"
                    ),
                    .passes(
                        "owner's type",
                        at: "Sources/Ledger/Read.swift",
                        "public func read(path: File.Path) {}"
                    ),
                    .breach(
                        "not public",
                        at: "Sources/Ledger/Read.swift",
                        count: 3,
                        "func read(path: String) {}\npublic struct Entry {\n    let path: String\n    private var commit: String\n}"
                    ),
                    .passes(
                        "local",
                        at: "Sources/Ledger/Local.swift",
                        "func read() {\n    let path: String = \"a\"\n    print(path)\n}"
                    ),
                    .passes(
                        "leaf target",
                        at: "Sources/Ledger SQL/Row.swift",
                        "public struct Row {\n    public var path: String\n}"
                    ),
                    .passes(
                        "a label in a words target",
                        at: "Sources/Ledger Words/Form.swift",
                        "public struct Form {\n    public let email: String\n    public let country: String\n}"
                    ),
                    .breach(
                        "a parameter in a words target",
                        at: "Sources/Ledger Words/Form.swift",
                        "public func greeting(email: String) {}"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Ledger Tests/Read.swift",
                        "public func read(path: String) {}"
                    ),
                    .passes(
                        "free text by its declaration",
                        at: "Sources/Ledger/Free.swift",
                        "extension Diagnostic {\n    public struct File {\n        public let filename: String?\n"
                            + "        public init(filename: String? = nil) {}\n    }\n}\n"
                            + "extension WHATWG.HTML.Download {\n    public struct Attribute {\n"
                            + "        public init(_ filename: String) {}\n    }\n}\n"
                            + "extension MCP.Server {\n    public init(version: String) {}\n}"
                    ),
                    .passes(
                        "the filename a content disposition suggests",
                        at: "Sources/Ledger/Disposition.swift",
                        "struct ContentDisposition {\n    var filename: String? { nil }\n}"
                    ),
                    .passes(
                        "a file as an engine names it",
                        at: "Sources/Ledger/Evidence.swift",
                        "extension Rule.Source.Repair {\n    package struct Evidence {\n        package let file: Swift.String\n"
                            + "        package init(file: Swift.String) {}\n    }\n}\n"
                            + "extension Rule.Source.Repair.Proposal {\n    package struct Edit {\n        package let path: Swift.String\n    }\n}"
                    ),
                    .breach(
                        "a free text name on another declaration",
                        at: "Sources/Ledger/Other.swift",
                        "extension Ledger {\n    public struct File {\n        public let filename: String?\n    }\n}"
                    ),
                    .passes(
                        "the host getaddrinfo takes",
                        at: "Sources/Ledger/Get.swift",
                        "extension ISO.`9945`.Kernel.Socket.Address.Info.List {\n"
                            + "    public static func get(host: String, service: String? = nil) {}\n}"
                    ),
                    .passes(
                        "the server a Windows UNC path names",
                        at: "Sources/Ledger/Root.swift",
                        "struct WindowsRootInfo {\n    var host: String?\n    init(host: String?) {}\n}"
                    ),
                    .breach(
                        "a host on another declaration",
                        at: "Sources/Ledger/Get.swift",
                        "extension Ledger.List {\n    public static func get(host: String, service: String? = nil) {}\n}"
                    ),
                    .passes(
                        "a code block's programming language",
                        at: "Sources/Ledger/Input.swift",
                        "extension Code.Block {\n    public struct Input {\n        public let language: String?\n"
                            + "        public init(language: String?) {}\n    }\n}"
                    ),
                    .breach(
                        "a human language",
                        at: "Sources/Ledger/Entry.swift",
                        count: 2,
                        "public struct Entry {\n    public let language: String?\n    public init(language: String?) {}\n}"
                    ),
                    .passes(
                        "a path of keys or names, as a list",
                        at: "Sources/Ledger/Error.swift",
                        "static func path(_ key: String, _ path: [String]) -> [String] { [key] + path }"
                    ),
                    .passes(
                        "a declaration's path in its module",
                        at: "Sources/Ledger/Interfaces.swift",
                        "extension Interfaces {\n    mutating func emitted(module: String, path: String) -> Bool { true }\n"
                            + "    static func split(_ path: String) -> String.Index? { nil }\n}"
                    ),
                    .passes(
                        "a declaration path and a JSON path by their names",
                        at: "Sources/Ledger/Entry.swift",
                        "public struct Entry {\n    public var symbolPath: String\n    public var jsonPath: String?\n}\n"
                            + "extension JSON {\n    public struct Path {\n        public init(_ path: String) {}\n    }\n}\n"
                            + "public struct Symbol {\n    public let path: String\n}"
                    ),
                    .breach(
                        "file paths beside a JSON or symbol type",
                        at: "Sources/Ledger/File.swift",
                        count: 5,
                        "extension JSON.File {\n    public init(path: String) {}\n}\n"
                            + "extension Symbol.Graph {\n    public init(path: String) {}\n    public func add(files: Int, paths: [String]) {}\n}\n"
                            + "extension Glob.Error {\n    init(from error: Directory.Error, path: String) {}\n}\n"
                            + "public struct List {\n    public var directory: [String]\n    public var filePath: [String]\n}"
                    ),
                    .passes(
                        "a link as a page writes it",
                        at: "Sources/Ledger/Page.swift",
                        "static func web(_ href: String) -> Bool { true }"
                    ),
                    .passes(
                        "call-site default",
                        at: "Sources/Ledger/Expect.swift",
                        "public func expect(filePath: String = #filePath) {}"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "public struct Entry {\n    public var path: Swift.String?\n}"
                    ),
                ]
            )
        }
    }
#endif
