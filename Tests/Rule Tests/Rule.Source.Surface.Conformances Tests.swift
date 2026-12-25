#if Command
    import Git
    import Rule
    import Rule_Source
    import Source_Measurement
    import Testing

    @Suite struct `Rule.Source.Surface.Conformances Tests` {
        static let upstream = Rule.Source.Surface.upstream(
            of: [
                (
                    path: "Sources/Combine/Subscriber.swift",
                    text: """
                    public protocol Cancelling {}

                    public protocol Subscriber: Cancelling {
                        func receive(subscription: Subscription)
                    }

                    class AnySubscriberBase: Subscriber {}

                    extension Date: @retroactive ExpressibleByStringLiteral {}

                    public struct DependencyValues {}

                    extension DependencyValues {
                        public struct Continuation {
                            public func yield(_ operation: () throws -> Void) rethrows {}
                        }
                    }

                    public struct Store {
                        public var value: Int { get throws { 0 } }
                        public func load(from reporters: [any Reporter]) throws {}
                    }
                    """
                )
            ]
        )

        static func passes(_ rule: Swift.String, at word: Swift.String, in text: Swift.String) -> Swift.Bool {
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            for (index, line) in lines.enumerated() {
                guard let found = line.indices.first(where: { line[$0...].hasPrefix(word) }) else { continue }
                return Rule.Source.Surface.Page(path: "Sources/Combine/Fork.swift", text: text).passes(
                    rule: rule,
                    line: index + 1,
                    column: line.utf8.distance(from: line.startIndex, to: found) + 1,
                    in: upstream
                )
            }
            return false
        }

        @Test func `untyped throws of the upstream's public API passes`() {
            let method = """
                public struct Store {
                    public func load(from reporters: [any Reporter]) throws {}
                }
                """
            let property = """
                extension Store {
                    public var value: Int { get throws { 1 } }
                }
                """
            #expect(Self.passes("untyped throws", at: "throws", in: method))
            #expect(Self.passes("untyped throws", at: "throws", in: property))
        }

        @Test func `a member passes that the fork declares in an extension of a nested type`() {
            let text = """
                extension DependencyValues.Continuation {
                    public func yield(_ operation: () throws -> Void) rethrows {}
                }
                """
            #expect(Self.passes("untyped throws", at: "throws", in: text))
        }

        @Test func `a retroactive conformance passes only where the upstream declares it`() {
            let upstreams = "extension Date: @retroactive ExpressibleByStringLiteral {}"
            let another = "extension Date: @retroactive ExpressibleByIntegerLiteral {}"
            let elsewhere = "extension URL: @retroactive ExpressibleByStringLiteral {}"
            #expect(Self.passes("AvoidRetroactiveConformances", at: "@retroactive", in: upstreams))
            #expect(!Self.passes("AvoidRetroactiveConformances", at: "@retroactive", in: another))
            #expect(!Self.passes("AvoidRetroactiveConformances", at: "@retroactive", in: elsewhere))
        }

        @Test func `untyped throws of the fork's own code is found`() {
            let method = """
                public struct Store {
                    public func save() throws {}
                }
                """
            let hidden = """
                struct Store {
                    func load(from reporters: [any Reporter]) throws {}
                }
                """
            let property = """
                public struct Store {
                    public var other: Int { get throws { 1 } }
                }
                """
            #expect(!Self.passes("untyped throws", at: "throws", in: method))
            #expect(!Self.passes("untyped throws", at: "throws", in: hidden))
            #expect(!Self.passes("untyped throws", at: "throws", in: property))
        }

        @Test func `a list of mixed types in the upstream's public declaration passes, and in the fork's own is found`() {
            let kept = """
                public struct Store {
                    public func load(from reporters: [any Reporter]) throws {}
                }
                """
            let own = """
                struct Store {
                    init(_ reporters: [any Reporter]) {}
                }
                """
            #expect(Self.passes("existential parameter", at: "any", in: kept))
            #expect(!Self.passes("existential parameter", at: "any", in: own))
        }

        @Test func `a witness of the upstream's public requirement passes, also through a superclass`() {
            let direct = """
                private final class Inner: Subscriber {
                    func receive(subscription: any Subscription) {}
                }
                """
            let inherited = """
                final class Box: AnySubscriberBase {
                    override func receive(subscription: any Subscription) {}
                }
                """
            #expect(Self.passes("existential parameter", at: "any", in: direct))
            #expect(Self.passes("existential parameter", at: "any", in: inherited))
        }

        @Test func `a declaration that witnesses no requirement of the upstream is found`() {
            let other = """
                final class Box: Cancelling {
                    func receive(subscription: any Subscription) {}
                }
                """
            let renamed = """
                final class Box: Subscriber {
                    func accept(subscription: any Subscription) {}
                }
                """
            #expect(!Self.passes("existential parameter", at: "any", in: other))
            #expect(!Self.passes("existential parameter", at: "any", in: renamed))
        }

        @Test(arguments: ["untyped throws", "existential parameter"])
        func `a repository that is no fork suppresses neither rule`(rule: Swift.String) {
            let standing = Rule.Repository.Standing(kind: "atom").with(upstream: Self.upstream)
            let revision = Swift.String(repeating: "a", count: 40)
            let subject = Rule.Source.Subject(identity: "rule-codes/fixture@\(revision)", root: "/fixture", artifacts: [])
            let finding = Rule.Source.Finding(
                rule: .init(engine: .init("swift-linter"), token: rule),
                diagnostic: .init(
                    location: .init(fileID: "Fixture.swift", filePath: "/fixture/Fixture.swift", line: 1, column: 1),
                    severity: .error,
                    identifier: rule,
                    message: rule
                ),
                repair: .unavailable(.init(code: "unavailable", detail: "Fixture.swift"))
            )
            let measurement = Rule.Source.Measurement(
                engine: .init("swift-linter"),
                subject: subject,
                rules: .init(active: [], applicable: []),
                files: ["/fixture/Fixture.swift"],
                verdict: .findings([finding])
            )
            let passed = Rule.Source.Application(standing: standing).passing([measurement], root: "/fixture/")
            #expect(passed.flatMap(\.suppressions).isEmpty)
        }
    }
#endif
