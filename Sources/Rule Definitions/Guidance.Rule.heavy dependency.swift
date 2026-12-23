#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `heavy dependency`: Self {
            Self(
                "heavy dependency",
                statement: "in a package something else depends on, no target but a test target links a heavy package (a database "
                    + "driver, NIO or an HTTP server, a UI architecture library, a system C library), and no target but a test "
                    + "target or a Test Support target links a Test Support.",
                reason: nil,
                basis: .judgement("R1"),
                fix: nil,
                cases: [
                    .init(
                        "trait",
                        "in a package something else depends on, no trait of a dependency brings in a heavy package. The root asks "
                            + "`‹package›` for its trait `‹trait›`, which every consumer then resolves; ask for it in a leaf."
                    ),
                    .init(
                        "linked Test Support",
                        "in a package something else depends on, no target but a test target links a heavy package (a database driver, "
                            + "NIO or an HTTP server, a UI architecture library, a system C library), and no target but a test target or a "
                            + "Test Support target links a Test Support. `‹target›` links ‹support›. Shipped code that links Test Support "
                            + "ships invented data; take what it needs from the other package's core, or move the dependency into a test "
                            + "target."
                    ),
                    .init(
                        "system library",
                        "in a package something else depends on, no target but a test target links a heavy package (a database driver, "
                            + "NIO or an HTTP server, a UI architecture library, a system C library), and no target but a test target or a "
                            + "Test Support target links a Test Support. `‹target›` is a system library. SwiftPM resolves the dependencies "
                            + "of every product of a dependency, used or not, so it reaches every consumer's `Package.resolved`; a test-only "
                            + "dependency reaches none. Move the code that names it into a leaf."
                    ),
                    .init(
                        "heavy product",
                        "in a package something else depends on, no target but a test target links a heavy package (a database driver, "
                            + "NIO or an HTTP server, a UI architecture library, a system C library), and no target but a test target or a "
                            + "Test Support target links a Test Support. `‹target›` links `‹product›` of `‹package›`. SwiftPM resolves the "
                            + "dependencies of every product of a dependency, used or not, so it reaches every consumer's "
                            + "`Package.resolved`; a test-only dependency reaches none. Move the code that names it into a leaf."
                    ),
                ],
                applies: .manifestFile,
                check: .detector(
                    sees: "in a root manifest, the targets that link a heavy package or a Test Support, system library targets "
                        + "and heavy traits asked of a dependency; test targets and leaf manifests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "driver in a root target",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: ["
                            + ".target(name: \"Census Store\", dependencies: [.product(name: \"SQLite\", package: \"sqlite\")])])"
                    ),
                    .passes(
                        "driver in a root test target",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: ["
                            + ".target(name: \"Census Store\", dependencies: [.product(name: \"SQL\", package: \"sql\")]), "
                            + ".testTarget(name: \"Census Store Tests\", dependencies: [\"Census Store\", "
                            + ".product(name: \"SQLite\", package: \"sqlite\")])])"
                    ),
                    .breach(
                        "hummingbird bridge",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: ["
                            + ".target(name: \"Census Site\", dependencies: [.product(name: \"HTTP Server Hummingbird\", "
                            + "package: \"http-server\"), .product(name: \"HTTP Server\", package: \"http-server\")])])"
                    ),
                    .breach(
                        "test support in a shipped root target",
                        at: "Package.swift",
                        "let package = Package(name: \"nl.census\", targets: ["
                            + ".target(name: \"NL Census\", dependencies: [.product(name: \"Census Test Support\", "
                            + "package: \"census\")]), .target(name: \"NL Census Test Support\", dependencies: [\"NL Census\", "
                            + ".product(name: \"Census Test Support\", package: \"census\")])])"
                    ),
                    .breach(
                        "heavy trait of a light package",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", dependencies: [.package(url: "
                            + "\"https://github.com/rule-codes/http-client\", branch: \"main\", traits: [\"AsyncHTTPClient\"])], "
                            + "targets: [.target(name: \"Census Remote\", dependencies: [.product(name: \"HTTP Client\", "
                            + "package: \"http-client\")])])"
                    ),
                    .outside(
                        "in a leaf",
                        at: "census-server/Package.swift",
                        "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\")], targets: [.target(name: \"Census Server\", dependencies: ["
                            + ".product(name: \"HTTP Server Hummingbird\", package: \"http-server\")])])"
                    ),
                    .outside(
                        "in a leaf linted on its own",
                        at: "Package.swift",
                        "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\")], targets: [.target(name: \"Census Server\", dependencies: ["
                            + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])"
                    ),
                ]
            )
        }
    }
#endif
