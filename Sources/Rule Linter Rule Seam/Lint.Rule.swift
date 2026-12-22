public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `core seam` = Lint.Rule(
        id: "core seam",
        default: .warning,
        controls: [
            .init(
                id: "core seam engine in a core beside its SQL target",
                source: #"let package = Package(name: "dossier", targets: [.target(name: "Dossier"), .target(name: "Dossier SQL")])"#,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Dossier/Access.Error.swift": "public import ISO_9075_Call_Level_Interface"]
            ),
            .init(
                id: "core seam framework in the package's own target",
                source: #"let package = Package(name: "swift-spindles", targets: [.target(name: "Spindles")])"#,
                path: "Package.swift",
                expectation: .findings(2),
                files: ["Sources/Spindles/Process.swift": "import SwiftUI\nimport PDFKit"]
            ),
            .init(
                id: "core seam adapter and portable imports",
                source: #"let package = Package(name: "dossier", targets: [.target(name: "Dossier"), .target(name: "Dossier Store")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: [
                    "Sources/Dossier/Reading.swift": "import Foundation\nimport Dependencies",
                    "Sources/Dossier Store/Store.swift": "import ISO_9075_Call_Level_Interface\nimport SQL",
                ]
            ),
            .init(
                id: "core seam outside the manifest",
                source: "import SQLite",
                path: "Sources/Dossier/Reading.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Seam.observation(of: source, severity: severity, identifier: "core seam") { site in
                guard let target = site.target, Lint.Seam.Manifest.isCore(target, in: site.manifest),
                    Lint.Seam.engines.contains(site.module) || Lint.Seam.interfaces.contains(site.module)
                        || Lint.Seam.platforms.contains(site.module)
                else { return nil }
                return "[core seam] [R2]: `\(site.module)` is imported by \(target), the package's core. A core target holds "
                    + "values and contracts, with no storage engine, UI framework or platform framework "
                    + ". Fix: move the code that needs it into `\(target) Store` or an "
                    + "adapter `\(target) <Framework>` behind a contract the core declares, and give the core its own type "
                    + "where it now names the module's."
            }
        }
    )
}

extension Lint.Rule {

    public static let `sql seam` = Lint.Rule(
        id: "sql seam",
        default: .warning,
        controls: [
            .init(
                id: "sql seam the engine in a SQL target",
                source: #"let package = Package(name: "burrow", targets: [.target(name: "Burrow SQL")])"#,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Burrow SQL/Burrow.Item.Text.swift": "public import SQLite"]
            ),
            .init(
                id: "sql seam SQLite's dialect in a SQL target",
                source: #"let package = Package(name: "Almanac", targets: [.target(name: "Almanac SQL")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Almanac SQL/Search.Text.swift": "public import SQL\nimport SQL_Macros\npublic import SQLite_SQL"]
            ),
            .init(
                id: "sql seam outside the manifest",
                source: "import SQLite",
                path: "Sources/Burrow SQL/Burrow.Item.Text.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Seam.observation(of: source, severity: severity, identifier: "sql seam") { site in
                guard let target = site.target, target.hasSuffix(" SQL"), Lint.Seam.executors.contains(site.module)
                else { return nil }
                return "[sql seam]: `\(site.module)` is imported by \(target). A SQL target holds rows and builders and "
                    + "executes nothing. Fix: import `SQLite_SQL` for SQLite's dialect (FTS5, JSON, dates, pragmas), which "
                    + "runs nothing, and move what executes a statement into the package's Store target."
            }
        }
    )
}

extension Lint.Rule {

    public static let `presentation seam` = Lint.Rule(
        id: "presentation seam",
        default: .warning,
        controls: [
            .init(
                id: "presentation seam the database in a Feature target",
                source: #"let package = Package(name: "orchard", targets: [.target(name: "Orchard Feature")])"#,
                path: "Package.swift",
                expectation: .findings(3),
                files: ["Sources/Orchard Feature/Organizer.swift": "import Orchard_SQL\nimport Orchard_Schema\nimport SQLite"]
            ),
            .init(
                id: "presentation seam the database in an executable named by its product",
                source: #"let package = Package(name: "lector", products: [.executable(name: "lector", targets: ["Lector Tool"])], targets: [.target(name: "Lector Tool")])"#,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Lector Tool/main.swift": "import SQL"]
            ),
            .init(
                id: "presentation seam the database in a host",
                source: #"let package = Package(name: "almanac", targets: [.target(name: "Almanac")])"#,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Hosts/Share/ShareViewController.swift": "import Almanac_SQLite"]
            ),
            .init(
                id: "presentation seam the database in a host of a leaf nested in the repository",
                source: #"let package = Package(name: "almanac-app", targets: [.target(name: "Almanac SwiftUI")])"#,
                path: "almanac-app/Package.swift",
                expectation: .findings(2),
                files: [
                    "almanac-app/Hosts/Share/ShareViewController.swift": "import Almanac_SQLite",
                    "almanac-app/Sources/Almanac SwiftUI/Inbox.swift": "import Almanac_Store",
                    "Sources/Almanac SwiftUI/Inbox.swift": "import Almanac_Store",
                ]
            ),
            .init(
                id: "presentation seam a DEBUG fixture and a command's schema",
                source: #"let package = Package(name: "trailmark", targets: [.target(name: "Trailmark Command"), .target(name: "Trailmark App")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: [
                    "Sources/Trailmark Command/Fixture.swift": "#if DEBUG\nimport Trailmark_Store\n#endif",
                    "Sources/Trailmark Command/Command.swift": "import Command_Schema\nimport Trailmark",
                    "Sources/Trailmark App/Composition.swift": "import Trailmark_Store\nimport SQLite",
                ]
            ),
            .init(
                id: "presentation seam outside the manifest",
                source: "import SQLite",
                path: "Hosts/Share/ShareViewController.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Seam.observation(of: source, severity: severity, identifier: "presentation seam") { site in
                guard site.isHost || site.target.map({ Lint.Seam.Manifest.isPresentation($0, in: site.manifest) }) == true,
                    Lint.Seam.isStorage(site.module), !Lint.Seam.isDebug(site.entry)
                else { return nil }
                let holder = site.isHost ? "a host" : site.target ?? "a target"
                return "[presentation seam] [L1]: `\(site.module)` is imported by \(holder). A Feature, SwiftUI, Command or MCP "
                    + "target, an executable and a host reach the database through the core's contracts, and only the "
                    + "composition (`X App`, `X Server`) plugs the store in. Fix: call "
                    + "the contract, and move the code that needs the module into `X Store` or the composition. An import "
                    + "inside `#if DEBUG` is allowed for fixtures."
            }
        }
    )
}

extension Lint.Rule {

    public static let `server seam` = Lint.Rule(
        id: "server seam",
        default: .warning,
        controls: [
            .init(
                id: "server seam a UI framework in the server's composition",
                source: #"let package = Package(name: "dossier-server", targets: [.target(name: "Dossier Server")])"#,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Dossier Server/Composition.swift": "import SwiftUI"]
            ),
            .init(
                id: "server seam the database in the server's composition",
                source: #"let package = Package(name: "dossier-server", targets: [.target(name: "Dossier Server")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Dossier Server/Composition.swift": "import Dossier_Store\nimport PostgreSQL\nimport Dossier_Site"]
            ),
            .init(
                id: "server seam the app's composition has UI",
                source: #"let package = Package(name: "dossier-app", targets: [.target(name: "Dossier App")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Dossier App/Composition.swift": "import SwiftUI\nimport Dossier_Store"]
            ),
            .init(
                id: "server seam outside the manifest",
                source: "import SwiftUI",
                path: "Sources/Dossier Server/Composition.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Seam.observation(of: source, severity: severity, identifier: "server seam") { site in
                guard let target = site.target, target.hasSuffix(" Server"), Lint.Seam.interfaces.contains(site.module)
                else { return nil }
                return "[server seam]: `\(site.module)` is imported by \(target). `X Server` composes the server: it "
                    + "opens the stores and mounts Site, and has no UI. Fix: move the code "
                    + "that needs the framework into the app leaf, its `X App` composition or an adapter there."
            }
        }
    )
}

extension Lint.Rule {

    public static let `store connection seam` = Lint.Rule(
        id: "store connection seam",
        default: .warning,
        controls: [
            .init(
                id: "store connection seam a query that takes a connection",
                source: "extension Scope {\n    public func excludedFiles(_ db: SQLite.Connection) throws -> Set<Int> { [] }\n}",
                path: "Sources/Almanac Store/Scope+Exclusion.swift",
                expectation: .findings(1),
                files: ["Sources/Almanac/Inbox.swift": "public protocol Interface {}"]
            ),
            .init(
                id: "store connection seam adapter, lifecycle and internal functions",
                source: """
                    extension Desk {
                        public static func sqlite(_ database: SQLite.Database) -> Self { Self() }
                        public static func migrate(_ database: SQLite.Database) throws {}
                        public static func install(_ values: [Int], into database: SQLite.Database) throws {}
                        func rows(_ db: SQLite.Connection) throws -> [Int] { [] }
                    }
                    """,
                path: "Sources/Dossier Store/Desk.swift",
                expectation: .clean,
                files: ["Sources/Dossier/Desk.swift": "public protocol Interface {}"]
            ),
            .init(
                id: "store connection seam a request's protocol witness",
                source: "public struct Recording: SQLite.Transaction {\n    public func run(_ db: SQLite.Connection) throws {}\n}",
                path: "Sources/Almanac Store/Finance.swift",
                expectation: .clean,
                files: ["Sources/Almanac/Inbox.swift": "public protocol Interface {}"]
            ),
            .init(
                id: "store connection seam a package with no contract",
                source: "extension Ruling {\n    public static func all(_ database: SQLite.Database) async throws -> [Self] { [] }\n}",
                path: "Sources/Tally Store/Tally.Ruling.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !Lint.Scope.Target.isTest(source.path), Lint.Scope.Target.named(source.path, suffix: " Store"),
                source.index.requirements["Interface"] != nil
            else { return [] }
            return Lint.Seam.Connection.Visitor.sites(in: source.tree).map { site in
                Lint.Scope.record(
                    at: site,
                    in: source,
                    severity: severity,
                    identifier: "store connection seam",
                    message: "[store connection seam]: `\(site.name.text)` is public and takes a database or a "
                        + "connection, in a package whose contracts are the way in. A Store target publishes open, "
                        + "migrate, install and contract adapters, the non-throwing static factories that return `Self`; "
                        + "an instance seeds its own values through the store's `install`. Fix: "
                        + "make it internal and reach it through an adapter of the contract, adding a contract method "
                        + "if none says this."
                )
            }
        }
    )
}

extension Lint.Rule {

    public static let `target role` = Lint.Rule(
        id: "target role",
        default: .warning,
        controls: [
            .init(
                id: "target role a leaf's role and a retired seam in a root",
                source: #"""
                    let package = Package(name: "acme.books", targets: [
                        .target(name: "Acme Books"), .target(name: "Acme Books SwiftUI"), .target(name: "Acme Books Live"),
                        .target(name: "Acme Books SQLite"), .target(name: "Tally"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "target role the roles of a root and of a leaf",
                source: #"""
                    let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme.books", path: "..")], targets: [
                        .target(name: "Acme Books SwiftUI"), .target(name: "Acme Books App"), .target(name: "Acme Books WebKit"),
                        .executableTarget(name: "acme-books"), .testTarget(name: "Acme Books App Tests"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "target role an instance opens with its code and its product's name",
                source: #"""
                    let package = Package(name: "nl.acme.books", dependencies: [.package(url: "https://github.com/acme/acme.books.git", branch: "main")], targets: [
                        .target(name: "NL Acme Books"), .target(name: "NL Acme Books Fixture"), .target(name: "Nl Acme Books Words"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target role a root role in a leaf",
                source: #"""
                    let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme.books", path: "..")], targets: [
                        .target(name: "Acme Books Feature"), .target(name: "Acme Books Store"), .target(name: "Acme Books SwiftUI"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "target role a product role in a host or instance",
                source: #"""
                    let package = Package(name: "acme-host", targets: [
                        .target(name: "Acme Host"), .target(name: "Acme Host SQL"), .target(name: "Acme Host HTML"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "target role a product name that differs only in case",
                source: #"""
                    let package = Package(name: "law-of-the-sea", targets: [
                        .target(name: "Law of the Sea"), .target(name: "Law of the Sea Store"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "target role outside the manifest",
                source: "import SwiftUI",
                path: "Sources/Acme Books SwiftUI/View.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "target role") { manifest in
                guard let product = Lint.Seam.Role.product(of: manifest) else { return [] }
                let isLeaf = Lint.Seam.Role.isLeaf(manifest)
                let isHost = Lint.Seam.Role.isHost(manifest)
                let isInstance = Lint.Seam.Role.instance(of: manifest) != nil
                return manifest.libraries.sorted().compactMap { target in
                    guard let node = manifest.declarations[target] else { return nil }
                    guard let role = Lint.Seam.Role.role(of: target, product: product) else {
                        return .init(
                            node: node,
                            message: "[target role] [G2]: `\(target)` does not open with the product's name, `\(product)`. A "
                                + "target is the product's name plus its role. Fix: "
                                + "rename it, or move a library that is true of no one product to its own repository (R13)."
                        )
                    }
                    let last = role.split(separator: " ").last.map(Swift::String.init) ?? role
                    if Lint.Seam.Role.retired.contains(last) {
                        return .init(
                            node: node,
                            message: "[target role] [G2]: `\(target)` carries a retired role, `\(last)`. The core takes the "
                                + "product's name alone, and a composition is `\(product) App` or `\(product) Server` in "
                                + "its leaf. Fix: rename it to its role."
                        )
                    }
                    if isHost, Lint.Seam.Role.hostForbidden.contains(last) {
                        return .init(
                            node: node,
                            message: "[target role] [R6] [L8]: `\(target)` carries the product role `\(last)` in a host "
                                + "repository. A host repository holds multi-product assembly only, never domain types, "
                                + "SQL, pages or features. Fix: move it into the owning product root."
                        )
                    }
                    if isInstance, Lint.Seam.Role.instanceForbidden.contains(last) {
                        return .init(
                            node: node,
                            message: "[target role] [R9] [L8]: `\(target)` carries the role `\(last)` in an instance "
                                + "repository. An instance holds owner- or jurisdiction-specific values and fixtures only. "
                                + "Fix: add a typed configuration knob in the product root and move this target upstream."
                        )
                    }
                    if isLeaf, role.isEmpty || Lint.Seam.Role.rootOnly.contains(last) {
                        return .init(
                            node: node,
                            message: "[target role] [R3] [L8]: `\(target)` is a root role in a leaf. Code that compiles "
                                + "without the leaf's heavy dependency belongs in the product root so every client and "
                                + "server shares it. Fix: move it into the root package."
                        )
                    }
                    guard !isLeaf, Lint.Seam.Role.leaf.contains(last) || Lint.Seam.Role.heavy.contains(last) else {
                        return nil
                    }
                    return .init(
                        node: node,
                        message: "[target role] [G2] [R3]: `\(target)` is a leaf's role in the root. `SwiftUI`, `Intents`, `App`, "
                            + "`Server` and a target named for a driver or a UI framework live in a leaf, "
                            + "`<product>-app` or `<product>-server`. Fix: move it "
                            + "into its leaf."
                    )
                }
            }
        }
    )
}

extension Lint.Rule {

    public static let `host boundary` = Lint.Rule(
        id: "host boundary",
        default: .warning,
        controls: [
            .init(
                id: "host boundary SQL macros and HTML CSS in a host repository",
                source: #"let package = Package(name: "acme-host", targets: [.target(name: "Acme Host")])"#,
                path: "Package.swift",
                expectation: .findings(3),
                files: ["Sources/Acme Host/Assembly.swift": "import SQL_Macros\nimport HTML_CSS\nimport SwiftUI"]
            ),
            .init(
                id: "host boundary assembly imports in a host repository",
                source: #"let package = Package(name: "acme-host", targets: [.target(name: "Acme Host")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Acme Host/Assembly.swift": "import HTML_Site\nimport HTTP_Server\nimport PostgreSQL"]
            ),
            .init(
                id: "host boundary product repository is not a host",
                source: #"let package = Package(name: "acme.books", targets: [.target(name: "Acme Books HTML")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Acme Books HTML/Page.swift": "import HTML_CSS\nimport SVG"]
            ),
            .init(
                id: "host boundary outside a target of a host",
                source: "import SQL_Macros",
                path: "Sources/Acme Books/Page.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "host boundary SQL, a response body, a parser and a type that is no composition",
                source: """
                    public struct Shop { public init() {} }
                    let query = "SELECT id FROM plans"
                    func page() -> Response { Response(status: .ok, body: "x") }
                    func read(_ data: Data) throws { _ = try JSONDecoder().decode(Payload.self, from: data) }
                    """,
                path: "Sources/Acme Host/Shop.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "host boundary a composition, a command and a failure are assembly",
                source: """
                    public struct Host { public init() {} }
                    public enum MountFailure: Error { case missing }
                    public struct Serve: AsyncParsableCommand { public init() {} }
                    struct Helper {}
                    let note = "Update the readme"
                    """,
                path: "Sources/Acme Host/Assembly.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            if Lint.Seam.Manifest.prefix(of: source.path.underlying) == nil {
                return Lint.Seam.Host.observation(of: source, severity: severity, identifier: "host boundary")
            }
            return Lint.Seam.observation(of: source, severity: severity, identifier: "host boundary") { site in
                guard Lint.Seam.Role.isHost(site.manifest), let target = site.target,
                    Lint.Seam.hostForbidden.contains(site.module)
                else { return nil }
                return "[host boundary] [R6] [L8]: `\(site.module)` is imported by `\(target)` in a host repository. "
                    + "A host repository holds multi-product assembly only: opening stores, mapping hosts to instances, "
                    + "and mounting each product's `Site`. Fix: move SQL queries, HTML/CSS/SVG pages and UI code into "
                    + "the owning product root or `rule.codes`."
            }
        }
    )
}

extension Lint.Rule {

    public static let `product edge` = Lint.Rule(
        id: "product edge",
        default: .warning,
        controls: [
            .init(
                id: "product edge another product's store, features and fixtures",
                source: #"""
                    let package = Package(name: "orchard", dependencies: [.package(url: "https://github.com/acme/dossier.git", branch: "main")], targets: [
                        .target(name: "Orchard", dependencies: [
                            .product(name: "Dossier Store", package: "dossier"), .product(name: "Dossier Test Support", package: "dossier"),
                        ]),
                        .target(name: "Orchard Feature", dependencies: [.product(name: "Dossier Feature", package: "dossier")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "product edge another product's words, view and adapter",
                source: #"""
                    let package = Package(name: "orchard", dependencies: [.package(url: "https://github.com/acme/dossier.git", branch: "main")], targets: [
                        .target(name: "Orchard", dependencies: [
                            .product(name: "Dossier Words", package: "dossier"), .product(name: "Dossier View", package: "dossier"),
                            .product(name: "Dossier Mail", package: "dossier"),
                        ]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "product edge another product's remote",
                source: #"""
                    let package = Package(name: "orchard", dependencies: [.package(url: "https://github.com/acme/dossier.git", branch: "main")], targets: [
                        .target(name: "Orchard", dependencies: [.product(name: "Dossier Remote", package: "dossier")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product edge another product's contract and api, its fixtures in tests, a rule.codes library and the leaf's root",
                source: #"""
                    let package = Package(name: "orchard-server", dependencies: [
                        .package(url: "https://github.com/acme/dossier.git", branch: "main"),
                        .package(name: "orchard", path: ".."),
                    ], targets: [
                        .target(name: "Orchard Server", dependencies: [
                            .product(name: "Dossier", package: "dossier"), .product(name: "Dossier API", package: "dossier"),
                            .product(name: "Orchard Store", package: "orchard"), .product(name: "SQL Test Support", package: "swift-sql"),
                        ]),
                        .testTarget(name: "Orchard Server Tests", dependencies: [.product(name: "Dossier Test Support", package: "dossier")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "product edge a vendor's interface is a library",
                source: #"""
                    let package = Package(name: "orchard", dependencies: [
                        .package(url: "https://github.com/rule-interfaces/upstash-qstash", branch: "main"),
                        .package(url: "https://github.com/rule-interfaces/wordpress", branch: "main"),
                    ], targets: [
                        .target(name: "Orchard QStash", dependencies: [
                            .product(name: "Upstash QStash", package: "upstash-qstash"),
                            .product(name: "WordPress HTTP Client", package: "wordpress"),
                        ]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "product edge an instance uses its product's store, and a host composes stores",
                source: #"""
                    let package = Package(name: "nl.acme.books", dependencies: [.package(url: "https://github.com/acme/acme.books.git", branch: "main")], targets: [
                        .target(name: "NL Acme Books Fixture", dependencies: [.product(name: "Acme Books Store", package: "acme.books")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "product edge a host repository composes stores",
                source: #"""
                    let package = Package(name: "acme-books-host", dependencies: [.package(url: "https://github.com/rule-codes/identity", branch: "main")], targets: [
                        .target(name: "Acme Books Host", dependencies: [.product(name: "Identity Store", package: "identity")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "product edge") { manifest in
                guard !Lint.Seam.Role.isHost(manifest) else { return [] }
                let own = Swift::Set(manifest.packages.filter { $0.path != nil }.map(\.identity))
                    .union(Lint.Seam.Role.instance(of: manifest).map { [$0.product] } ?? [])
                return Lint.Seam.Manifest.targets(of: manifest).sorted().flatMap { target in
                    (manifest.dependencies[target] ?? []).compactMap { dependency -> Lint.Seam.Manifest.Finding? in
                        guard let package = dependency.package, !own.contains(package), !Lint.Seam.Role.isLibrary(package, in: manifest)
                        else { return nil }
                        let primary = Lint.Seam.Role.words(of: package).joined(separator: " ")
                        guard dependency.name != primary, dependency.name != primary + " API" else { return nil }
                        let role = Lint.Seam.Role.role(of: dependency.name, product: primary).map { "`\($0)`" } ?? "product"
                        return .init(
                            node: dependency.node,
                            message: "[product edge] [R13]: `\(target)` uses `\(dependency.name)`, another product's \(role). Another "
                                + "product takes only its contract target `\(primary)` and its `\(primary) API`, as a "
                                + "client, and its Test Support only in a test target; a host repository mounts its "
                                + "`Store` and `Site`. Fix: go through its client contracts, or move what both need into "
                                + "a library of its own."
                        )
                    }
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `intents store` = Lint.Rule(
        id: "intents store",
        default: .warning,
        controls: [
            .init(
                id: "intents store store and sql",
                source: #"""
                    let package = Package(name: "census-app", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Intents", dependencies: [
                            .product(name: "Census Store", package: "census"), .product(name: "Census SQL", package: "census"),
                            .product(name: "Census", package: "census"),
                        ]),
                    ])
                    """#,
                path: "census-app/Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "intents store contracts only",
                source: #"""
                    let package = Package(name: "census-app", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Intents", dependencies: [
                            .product(name: "Census", package: "census"), .product(name: "Census Feature", package: "census"),
                        ]),
                        .target(name: "Census App", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """#,
                path: "census-app/Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "intents store") { manifest in
                Lint.Seam.Manifest.targets(of: manifest).sorted().filter { $0 == "Intents" || $0.hasSuffix(" Intents") }
                    .flatMap { target in
                        (manifest.dependencies[target] ?? []).compactMap { dependency -> Lint.Seam.Manifest.Finding? in
                            let last = dependency.name.split(separator: " ").last.map(Swift::String.init) ?? ""
                            guard ["Store", "SQL", "Schema"].contains(last) else { return nil }
                            return .init(
                                node: dependency.node,
                                message: "[intents store] [N5]: an `Intents` target reaches the store through the "
                                    + "core's client contracts, as a feature does, never through a `Store`, `SQL` or "
                                    + "`Schema` target. `\(target)` depends on `\(dependency.name)`; call a contract, "
                                    + "and let the app's composition plug the store in."
                            )
                        }
                    }
            }
        }
    )
}

extension Lint.Rule {
    public static let `leaf root` = Lint.Rule(
        id: "leaf root",
        default: .warning,
        controls: [
            .init(
                id: "leaf root by url",
                source: #"""
                    let package = Package(name: "census-server", dependencies: [
                        .package(url: "https://github.com/rule-codes/census", branch: "main"),
                    ], targets: [.target(name: "Census Server", dependencies: [.product(name: "Census", package: "census")])])
                    """#,
                path: "census-server/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "leaf root by path",
                source: #"""
                    let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")],
                        targets: [.target(name: "Census Server", dependencies: [.product(name: "Census", package: "census")])])
                    """#,
                path: "census-server/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "leaf root a root names others by url",
                source: #"let package = Package(name: "census", dependencies: [.package(url: "https://github.com/rule-codes/sql", branch: "main")])"#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "leaf root") { manifest in
                guard manifest.nested, let name = manifest.name else { return [] }
                var words = name.split(separator: "-").map(Swift::String.init)
                guard words.count > 1, let last = words.last, Lint.Seam.Role.leaves.contains(last) else { return [] }
                words.removeLast()
                let root = words.joined(separator: "-")
                return manifest.packages.compactMap { package in
                    guard let url = package.url,
                        Swift::String(package.identity.map { $0 == "." ? "-" : $0 }) == root
                    else { return nil }
                    return .init(
                        node: package.node,
                        message: "[leaf root] [R4]: a leaf names its root by path, as `.package(name: "
                            + "\"\(package.identity)\", path: \"..\")`, so it builds against the root of its own "
                            + "checkout. `\(name)` names it by URL, `\(url)`; name it by path."
                    )
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `dependencies import` = Lint.Rule(
        id: "dependencies import",
        default: .warning,
        controls: [
            .init(
                id: "dependencies import in a store and a core",
                source: #"let package = Package(name: "acme-books", targets: [.target(name: "Acme Books"), .target(name: "Acme Books Store")])"#,
                path: "Package.swift",
                expectation: .findings(2),
                files: [
                    "Sources/Acme Books/Shelf.swift": "import Dependency",
                    "Sources/Acme Books Store/Store.swift": "import Dependencies",
                ]
            ),
            .init(
                id: "dependencies import in its targets",
                source: #"""
                    let package = Package(name: "acme-books", targets: [
                        .target(name: "Acme Books Dependency"), .target(name: "Acme Books Feature"),
                        .target(name: "Acme Books App"), .executableTarget(name: "acme-books"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean,
                files: [
                    "Sources/Acme Books Dependency/Keys.swift": "import Dependency",
                    "Sources/Acme Books Feature/Shelf.swift": "import Dependency",
                    "Sources/Acme Books App/App.swift": "import Dependency",
                    "Sources/acme-books/main.swift": "import Dependency",
                ]
            ),
            .init(
                id: "dependencies import in the package of the library",
                source: #"""
                    let package = Package(name: "dependency", targets: [
                        .target(name: "Dependency"), .target(name: "Dependency Test Support", path: "Tests/Support"),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Tests/Support/Trait.swift": "public import Dependency"]
            ),
        ],
        observe: { source, severity in
            Lint.Seam.observation(of: source, severity: severity, identifier: "dependencies import") { site in
                guard ["Dependency", "Dependencies", "DependenciesMacros"].contains(site.module), let target = site.target,
                    !site.manifest.executables.contains(target), !site.manifest.libraries.contains(site.module)
                else { return nil }
                let role = target.split(separator: " ").last.map(Swift::String.init) ?? target
                guard !["Dependency", "Feature", "App", "Server"].contains(role) else { return nil }
                return "[dependencies import] [L6]: a library declares a dependency in a `Dependency` target, reads it in a "
                    + "`Feature` target and sets it in a composition (`App`, `Server`, an executable); no other target "
                    + "of a library imports the dependencies library. `\(target)` imports `\(site.module)`; take what it needs as "
                    + "a parameter."
            }
        }
    )
}

extension Lint.Rule {
    public static let `host repository` = Lint.Rule(
        id: "host repository",
        default: .warning,
        controls: [
            .init(
                id: "host repository a leaf, an outside library, no executable and no tests",
                source: #"""
                    let package = Package(name: "acme-host", dependencies: [
                        .package(url: "https://github.com/acme/census-server", branch: "main"),
                        .package(url: "https://github.com/vapor/vapor", from: "4.0.0"),
                        .package(url: "https://github.com/rule-codes/http-server", branch: "main"),
                    ], targets: [.target(name: "Acme Host")])
                    """#,
                path: "Package.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "host repository roots and rule.codes libraries",
                source: #"""
                    let package = Package(name: "acme-host", dependencies: [
                        .package(url: "https://github.com/coenttb/census", branch: "main"),
                        .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                        .package(url: "https://github.com/rule-codes/http-server", branch: "main"),
                        .package(url: "https://github.com/rule-interfaces/stripe", branch: "main"),
                    ], targets: [.executableTarget(name: "Acme Host"), .testTarget(name: "Acme Host Tests")])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "host repository a product is no host",
                source: #"let package = Package(name: "census", dependencies: [.package(url: "https://github.com/vapor/vapor", from: "4.0.0")])"#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "host repository") { manifest in
                guard Lint.Seam.Role.isHost(manifest), let name = manifest.name else { return [] }
                let statement =
                    "[host repository] [R6]: a host repository composes product roots into one server: it depends "
                    + "only on product roots and on libraries of rule-codes, rule-forks and rule-interfaces, and "
                    + "has an executable target and a test target."
                var findings: [Lint.Seam.Manifest.Finding] = manifest.packages.compactMap { package in
                    let last = package.identity.split(separator: "-").last.map(Swift::String.init) ?? ""
                    let owner = package.url.flatMap(Lint.Seam.Role.owner(of:))
                    let library = owner.map { Lint.Seam.Role.libraries.contains($0) } ?? false
                    let leaf = !library && package.identity.contains("-") && Lint.Seam.Role.leaves.contains(last)
                    let outside = package.path == nil && !(owner.map { Lint.Seam.Role.products.contains($0) } ?? false)
                    guard leaf || outside else { return nil }
                    return .init(
                        node: package.node,
                        message: statement + " `\(name)` depends on `\(package.identity)`, "
                            + (leaf ? "a leaf; depend on its root." : "a library from outside; use a rule.codes library.")
                    )
                }
                guard let anchor = manifest.anchor else { return findings }
                if manifest.executables.isEmpty {
                    findings.append(.init(node: anchor, message: statement + " `\(name)` has no executable target."))
                }
                if manifest.tests.isEmpty {
                    findings.append(.init(node: anchor, message: statement + " `\(name)` has no test target."))
                }
                return findings
            }
        }
    )
}

extension Lint.Rule {
    public static let `instance dependency` = Lint.Rule(
        id: "instance dependency",
        default: .warning,
        controls: [
            .init(
                id: "instance dependency in a product",
                source: #"""
                    let package = Package(name: "census", dependencies: [
                        .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                    ], targets: [.target(name: "Census")])
                    """#,
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "instance dependency an instance names its product, a host its instances",
                source: #"""
                    let package = Package(name: "nl.census", dependencies: [
                        .package(url: "https://github.com/rule-codes/census", branch: "main"),
                        .package(url: "https://github.com/rule-codes/rule.codes", branch: "main"),
                    ], targets: [.target(name: "NL Census")])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "instance dependency a host composes instances",
                source: #"""
                    let package = Package(name: "rule-law-host", dependencies: [
                        .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                    ], targets: [.executableTarget(name: "Rule Law Host")])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "instance dependency") { manifest in
                guard !Lint.Seam.Role.isHost(manifest) else { return [] }
                let own = Lint.Seam.Role.instance(of: manifest)
                return manifest.packages.compactMap { package in
                    guard let code = Lint.Seam.Role.code(of: package.identity),
                        own.map({ "\($0.code).\($0.product)" != package.identity }) ?? true
                    else { return nil }
                    return .init(
                        node: package.node,
                        message: "[instance dependency] [R9]: an instance holds one owner's or one jurisdiction's "
                            + "values for a product, and only a host repository composes it. `\(manifest.name ?? "")` "
                            + "depends on the instance `\(package.identity)` (`\(code)`); move what it needs into the "
                            + "product root, or compose the two in a host repository."
                    )
                }
            }
        }
    )
}
