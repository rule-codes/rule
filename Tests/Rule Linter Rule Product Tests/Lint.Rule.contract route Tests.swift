#if Command
    import Foundation
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `contract route Tests` {}
    }

    extension `Lint.Rule Tests`.`contract route Tests` {
        static let manifest = """
            let package = Package(name: "census", targets: [
                .target(name: "Census"),
                .target(name: "Census API", dependencies: ["Census"]),
                .target(name: "Census Remote", dependencies: ["Census", "Census API"]),
            ])
            """

        static let contract = """
            extension Census {
                @Interface
                public struct Directory: Directory.Interface, Sendable {
                    public protocol Interface {
                        func home(_ language: Language) async throws(Absence) -> Home
                        func party(id: Slug) async throws(Absence) -> Party
                        func labels() async throws(Absence) -> [Label]
                        func pinned() async -> Census.Directory
                    }
                }
                @Interface
                public struct Clock: Clock.Interface, Sendable {
                    public protocol Interface {
                        func now() async -> Instant
                    }
                }
            }
            """

        static let routes = """
            extension Census.Directory: HTTP.Routable {
                public static var router: some HTTP.Router.`Protocol`<Call> {
                    Optic.Case.Coder(Call.cases.party.prism, Call.cases.party.fold, absent: .mismatch) {
                        .post
                    }
                }
            }
            """

        static let remote = """
            extension Census.Directory {
                public init(remote client: HTTP.Client) { fatalError() }
            }
            """

        static func findings(files: [Swift::String: Swift::String]) throws -> [Diagnostic.Record] {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("contract-route-\(UUID().uuidString)").path
            defer { try? FileManager.default.removeItem(atPath: root) }
            let path = "Sources/Census/Census.Directory.swift"
            for (relative, text) in files.merging([path: contract], uniquingKeysWith: { $1 }) {
                let url = URL(fileURLWithPath: root + "/" + relative)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: url)
            }
            let parsed = Lint.Source.parsed(from: contract, file: Lint.Source.Name(root + "/" + path), path: Path::Path(stringLiteral: path))
            return Lint.Rule.`contract route`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`contract route Tests` {
        @Test
        func `each operation of a contract the remote answers with no route in the api is flagged`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/Census.Directory+HTTP.Routable.swift": Self.routes,
                "Sources/Census Remote/Census.Directory.swift": Self.remote,
            ])
            #expect(findings.map(\.location.line) == [5, 7])
            #expect(findings.first?.message.contains("`Directory.home` has no route in `Census API`") == true)
        }

        @Test
        func `a contract whose router is derived needs no route case`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/Census.Directory+HTTP.Interface.swift": "extension Census.Directory: HTTP.Interface {}",
                "Sources/Census Remote/Census.Directory.swift": Self.remote,
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `a contract the remote does not answer is not flagged`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/Census.Directory+HTTP.Routable.swift": Self.routes,
                "Sources/Census Remote/Census.Other.swift": "extension Census.Other {}",
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `a product without a remote is not flagged`() throws {
            let manifest = """
                let package = Package(name: "census", targets: [.target(name: "Census"), .target(name: "Census API")])
                """
            let findings = try Self.findings(files: [
                "Package.swift": manifest,
                "Sources/Census API/Census.Directory+HTTP.Routable.swift": Self.routes,
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `every operation is flagged when the api routes none of the contract`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/JSON.Body.swift": "struct Body {}",
                "Sources/Census Remote/Census.Directory.swift": Self.remote,
            ])
            #expect(findings.count == 3)
        }
    }
#endif
