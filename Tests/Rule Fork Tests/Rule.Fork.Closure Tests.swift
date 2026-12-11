import Rule
import Testing

@testable import Rule_Fork

@Suite struct `Rule.Fork.Closure Tests` {
    typealias Closure = Rule.Fork.Closure
    typealias Upstream = Closure.Upstream

    static let root = """
        // swift-tools-version: 6.0
        import PackageDescription

        let package = Package(
          name: "root",
          dependencies: [
            .package(url: "https://github.com/outside/a", from: "1.0.0"),
            // .package(url: "https://github.com/outside/commented", from: "1.0.0"),
            .package(url: "https://github.com/swiftlang/swift-syntax", "509.0.0"..<"605.0.0"),
          ],
          targets: [
            .target(name: "Root", dependencies: [.product(name: "A", package: "a")]),
            .macro(name: "RootMacros", dependencies: [.product(name: "SwiftSyntaxMacros", package: "swift-syntax")]),
            .testTarget(name: "RootTests", dependencies: ["Root", .target(name: "Root")]),
          ]
        )

        #if !os(WASI)
          package.dependencies.append(
            .package(url: "https://github.com/outside/b.git", from: "0.2.0")
          )
          package.targets.append(
            .testTarget(name: "RootMacroTests", dependencies: [.product(name: "B", package: "b")])
          )
        #endif
        """

    static let a = """
        let package = Package(
          name: "a",
          dependencies: [.package(url: "https://github.com/outside/c", from: "1.0.0")],
          targets: [.target(name: "A", dependencies: [.product(name: "C", package: "c")])]
        )
        """

    static let b = """
        let package = Package(
          name: "b",
          dependencies: [
            .package(url: "git@github.com:outside/c.git", from: "1.0.0"),
            .package(url: "https://github.com/outside/d", from: "1.0.0"),
          ],
          targets: [.target(name: "B", dependencies: [.product(name: "C", package: "c"), .product(name: "D", package: "d")])]
        )
        """

    static let d = """
        let package = Package(
          name: "d",
          dependencies: [.package(url: "https://github.com/outside/root", from: "1.0.0")],
          targets: [.target(name: "D"), .testTarget(name: "DTests", dependencies: [.product(name: "Root", package: "root")])]
        )
        """

    static let manifests: [Swift.String: Swift.String] = [
        "outside/root": root, "outside/a": a, "outside/b": b, "outside/c": "let package = Package(name: \"c\")", "outside/d": d,
    ]

    static func closure() throws -> Closure {
        let upstream = try #require(Upstream("outside/root"))
        return Closure(
            upstream: upstream,
            manifest: { Self.manifests[$0.repository] },
            fork: { $0.name == "a" ? $0.fork : nil }
        )
    }

    @Test func `an upstream is read from owner and name, an address or an SSH address`() throws {
        let short = try #require(Upstream("pointfreeco/swift-dependencies"))
        #expect(short.address == "https://github.com/pointfreeco/swift-dependencies")
        #expect(short.fork == "rule-forks/pointfreeco-swift-dependencies")
        #expect(Upstream("https://github.com/pointfreeco/swift-dependencies.git/") == short)
        #expect(Upstream("git@github.com:PointFree/Swift-Dependencies.git")?.repository == "PointFree/Swift-Dependencies")
        #expect(Upstream("swift-dependencies") == nil)
    }

    @Test func `a manifest's dependencies are read with what needs them, comments left out`() {
        let edges = Closure.edges(in: Self.root)
        #expect(edges.map(\.upstream.repository) == ["outside/a", "swiftlang/swift-syntax", "outside/b"])
        #expect(edges.map(\.need) == [.library, .library, .tests])
    }

    @Test func `the closure is bottom-up and names a package met twice once`() throws {
        let closure = try Self.closure()
        #expect(closure.entries.map(\.upstream.name) == ["c", "a", "swift-syntax", "d", "b"])
        #expect(closure.entries.map(\.need) == [.library, .library, .library, .tests, .tests])
    }

    @Test func `an existing fork is marked, and a package rule.codes never forks is not wanted`() throws {
        let closure = try Self.closure()
        #expect(closure.entries[1].standing == .forked("rule-forks/outside-a"))
        #expect(closure.entries[2].standing == .replaced("coupled to the toolchain"))
        #expect(closure.wanted.map(\.upstream.name) == ["c", "d", "b"])
        #expect(closure.report.contains("5. outside/b (tests): to fork as rule-forks/outside-b"))
        #expect(closure.report.hasSuffix("5 packages beneath outside/root: 3 to fork, 1 forked, 1 not forked"))
    }

    @Test func `a package whose manifest cannot be read is still to fork, marked unread`() throws {
        let upstream = try #require(Upstream("outside/root"))
        let closure = Closure(upstream: upstream, manifest: { $0.name == "root" ? Self.root : nil }, fork: { _ in nil })
        #expect(closure.entries.map(\.upstream.name) == ["a", "swift-syntax", "b"])
        #expect(closure.entries[0].standing == .unread)
    }
}
