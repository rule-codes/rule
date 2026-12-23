#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `route as text`: Self {
            Self(
                "route as text",
                statement: "a request is read into a route by an http-router router, the value that also prints the route's address.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "outside tests, in a file that imports HTTP, a comparison, prefix test, split or `switch` with "
                        + "literals over the request's path or reference; a file path and a route parsed by a router are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "switch over a bound path",
                        at: "Sources/Delivery Server/Server.swift",
                        count: 2,
                        "import HTTP\nlet root = \"/\"\n"
                            + "func handle(_ request: HTTP.Request) async -> HTTP.Response {\n"
                            + "    let path = Swift.String((request.target.reference ?? \"\").prefix { $0 != \"?\" })\n"
                            + "    if path.hasPrefix(\"/v2/\") { return await served.publishing(request) }\n"
                            + "    switch path {\n    case root: return home()\n    default: return missing()\n    }\n}"
                    ),
                    .breach(
                        "method and path",
                        at: "Sources/Identity Server/Account.swift",
                        count: 2,
                        "import IETF_RFC_9110\n"
                            + "func handle(_ request: HTTP.Request) async -> HTTP.Response {\n"
                            + "    let path = request.target.path\n"
                            + "    let parts = path.split(separator: \"/\")\n"
                            + "    switch (request.method, path) {\n    case (.post, \"/account/name\"): return rename()\n"
                            + "    default: return missing()\n    }\n}"
                    ),
                    .passes(
                        "through a router",
                        at: "Sources/Census Server/Server.swift",
                        "import HTTP\n"
                            + "func handle(_ request: HTTP.Request) async -> HTTP.Response {\n"
                            + "    guard let route = try? Route.router.parse(request) else { return missing() }\n"
                            + "    switch route {\n    case .home: return home()\n    case .account(let id): return account(id)\n    }\n}"
                    ),
                    .passes(
                        "file paths",
                        at: "Sources/Census Server/Files.swift",
                        "import HTTP\n"
                            + "func load(_ path: Swift.String) -> Bool {\n"
                            + "    let parts = path.split(separator: \"/\")\n"
                            + "    return path.hasPrefix(\"/usr\") || parts.last == \"Package.swift\"\n}"
                    ),
                    .passes(
                        "without http",
                        at: "Sources/Census Server/Server.swift",
                        "func handle(_ request: Request) {\n"
                            + "    if request.target.path == \"/\" { home() }\n}"
                    ),
                    .outside(
                        "in tests",
                        at: "Tests/Census Server Tests/Server Tests.swift",
                        "import HTTP\nlet home = request.target.path == \"/\""
                    ),
                ]
            )
        }
    }
#endif
