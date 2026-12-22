public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `contract by hand` = Lint.Rule(
        id: "contract by hand",
        default: .warning,
        controls: [
            .init(
                id: "contract by hand router written over a contract",
                source: "extension Census.Directory: HTTP.Routable {}",
                path: "Sources/Census API/Census.Directory+HTTP.Routable.swift",
                expectation: .findings(1),
                files: [
                    "Sources/Census/Census.Directory.swift": "extension Census {\n    @Interface\n"
                        + "    public struct Directory: Directory.Interface {\n        public protocol Interface {\n"
                        + "            func home() async throws(Absence) -> Home\n        }\n    }\n}"
                ]
            ),
            .init(
                id: "contract by hand derived router",
                source: "extension Census.Directory: HTTP.Interface {}",
                path: "Sources/Census API/Census.Directory+HTTP.Interface.swift",
                expectation: .clean,
                files: [
                    "Sources/Census/Census.Directory.swift": "extension Census {\n    @Interface\n"
                        + "    public struct Directory: Directory.Interface {\n        public protocol Interface {\n"
                        + "            func home() async throws(Absence) -> Home\n        }\n    }\n}"
                ]
            ),
            .init(
                id: "contract by hand remote built by closures",
                source: "extension Census.Directory: HTTP.Interface {}\nextension Census.Directory {\n"
                    + "    static func remote(_ client: HTTP.Client) -> Self {\n"
                    + "        Self(home: { () async throws(Absence) -> Home in try await client.home() })\n    }\n}",
                path: "Sources/Census Remote/Census.Directory.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "contract by hand remote that sends",
                source: "extension Census.Directory: HTTP.Interface {}\nextension Census.Directory {\n"
                    + "    init(client: HTTP.Client) { self.init(over: client) }\n}\n"
                    + "let directory = Census.Directory(sending: { request in try await client.send(request) })",
                path: "Sources/Census Remote/Census.Directory.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "contract by hand") { place in
                guard !place.test else { return nil }
                var findings = ContractByHandVisitor.routers(in: source.tree, requirements: source.index.requirements)
                    .map { found in
                        (
                            found.position,
                            "[contract by hand] [C4]: a product's router is derived from its contract. "
                                + "`\(found.contract)` is an `@Interface` contract, so declare "
                                + "`extension \(found.contract): HTTP.Interface {}` with one `HTTP.Operation` for each "
                                + "operation; it gives the router, the server's answer and the client."
                        )
                    }
                if place.role == "Remote" {
                    findings += ContractByHandVisitor.closures(in: source.tree, root: Lint.Rule.Scope.File.root(of: source))
                        .map { found in
                            (
                                found.position,
                                "[contract by hand] [C4]: `\(found.contract)` is `HTTP.Interface`, so "
                                    + "`\(found.contract)(sending:)` is its client. `\(place.target)` builds it by "
                                    + "closures; hand `sending:` the function that sends a request."
                            )
                        }
                }
                return findings
            }
        }
    )
}
