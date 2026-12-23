#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `route as text Tests` {
            @Test
            func `a target compared, split and switched over as text is flagged`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import IETF_RFC_9110
                    let new = "/new"
                    func handle(_ request: HTTP.Request) async -> HTTP.Response {
                        guard let reference = request.target.reference else { return missing() }
                        let path = Swift.String(reference.prefix { $0 != "?" })
                        if path == "/" { return home() }
                        if "/health" != request.target.path { log() }
                        if path.hasSuffix(".json") || path.contains("/admin") { return refused() }
                        let segments = path.split(separator: "/")
                        switch path {
                        case new: return create()
                        default: return missing()
                        }
                    }
                    """,
                    at: "Sources/Delivery Server/Server.swift"
                )
                #expect(findings.count == 6)
            }

            @Test
            func `file-path code that does not read a request's target passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func asset(_ path: Swift.String, request: HTTP.Request) -> Swift.Bool {
                        let parts = path.split(separator: "/")
                        let target = request.target
                        switch path {
                        case "/style.css": return true
                        default: return path.hasPrefix("/static/") || parts.first == "files"
                        }
                    }
                    """,
                    at: "Sources/Census Server/Files.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `a later function's own path parameter passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func handle(_ request: HTTP.Request) async -> HTTP.Response {
                        let path = request.target.path
                        if path == "/" { return home() }
                        return missing()
                    }
                    func load(_ path: Swift.String) -> [Swift.Substring] {
                        path.split(separator: "/")
                    }
                    func asset(named name: Swift.String) -> Swift.Bool {
                        let path = name
                        return path.hasSuffix(".css")
                    }
                    """,
                    at: "Sources/Delivery Server/Server.swift"
                )
                #expect(findings.count == 1)
            }

            @Test
            func `a check that a return address is relative passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func back(_ request: HTTP.Request) -> Swift.String {
                        guard let reference = request.target.reference,
                            reference.hasPrefix("/"), !reference.hasPrefix("//")
                        else { return Route.home.address }
                        return reference
                    }
                    """,
                    at: "Sources/Identity Server/Back.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `a handler that routes through an http-router router passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func handle(_ request: HTTP.Request) async -> HTTP.Response {
                        guard let route = try? Route.router.parse(request) else { return missing() }
                        switch route {
                        case .home: return home()
                        case .survey(let id): return survey(id, back: Route.home.address)
                        }
                    }
                    """,
                    at: "Sources/Census Server/Server.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `every control holds`() {
                for control in Lint.Rule.`route as text`.controls {
                    let observation = Lint.Rule.`route as text`.observation(control.source, at: control.path.underlying)
                    #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                }
            }
        }
    }
#endif
