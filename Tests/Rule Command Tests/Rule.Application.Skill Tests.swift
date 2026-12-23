#if Command
    import Cardinal
    import Guidance
    import JSON
    import Rule
    import Rule_Checkout
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Skill {
        @Suite struct Test {
            static let answer = Guidance.Answer(
                parts: [
                    .init(id: "rule-codes-sql", text: "Write one statement per question.\n", facts: ["depends on sql", "writes source"]),
                    .init(id: "rule-codes-architecture/references/order", text: "Work top to bottom.", facts: []),
                ],
                past: Cardinal(2)
            )

            static func stand(in root: Swift.String) throws -> Swift.String {
                let bytes = Self.answer.json.serialize(as: [Swift.UInt8].self)
                let text = "{\"release\":\"2026.12.20\"," + Swift.String(decoding: bytes.dropFirst(), as: Swift.UTF8.self)
                try Rule.Application.Rename.write(text, to: Rule.Application.Compose.path("\(root)/guidance.json"))
                return "file://\(root)/guidance.json"
            }

            @Test func `the checkout holds origin's repository, the manifest's dependencies and the stated targets and kinds`() throws {
                let root = "/tmp/rule-skill-checkout-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Allocations.create(root)
                let manifest = """
                    let package = Package(name: "kit", dependencies: [
                        .package(url: "https://github.com/rule-codes/sql", branch: "main"),
                        .package(url: "https://github.com/rule-codes/json.git", branch: "main"),
                    ])
                    """
                try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(root)/Package.swift"))
                let checkout = try Rule.Application.Skill.checkout(
                    root: root,
                    remote: "https://github.com/rule-codes/kit.git",
                    targets: ["Kit"],
                    kinds: ["test", "source"]
                )
                #expect(
                    checkout
                        == Rule.Checkout(
                            repository: .init(owner: "rule-codes", name: "kit"),
                            dependencies: ["json", "sql"],
                            targets: ["Kit"],
                            kinds: [.source, .test]
                        )
                )
                #expect(throws: Rule.Error.self) {
                    try Rule.Application.Skill.checkout(root: root, remote: "https://github.com/rule-codes/kit", targets: [], kinds: ["readme"])
                }
            }

            @Test func `an answer from the address prints as markdown, each part under its id with its reason`() throws {
                let root = "/tmp/rule-skill-answer-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Allocations.create(root)
                let address = try Self.stand(in: root)
                let repository = Rule.Repository.Slug(owner: "rule-codes", name: "kit")
                let checkout = Rule.Checkout(repository: repository, dependencies: ["sql"], kinds: [.source])
                let text = try Rule.Application.Skill.asked(address, checkout: checkout)
                #expect(
                    try Rule.Application.Skill.markdown(text, repository: repository)
                        == """
                        Guidance of release 2026.12.20 for rule-codes/kit.
                        Facts that fit: depends on sql, writes source.

                        ## rule-codes-sql

                        Fits because: depends on sql, writes source.

                        Write one statement per question.

                        ## rule-codes-architecture/references/order

                        Fits: always.

                        Work top to bottom.

                        ## Not sent

                        2 parts that fit: past the bound of bytes of one answer.

                        """
                )
            }

            @Test func `parts the answer could not judge are named, never counted as none`() throws {
                let text = #"{"release":"2026.12.22","class":null,"unknown":["rule-codes-architecture","rule-codes-forks"],"parts":[],"past":0}"#
                let markdown = try Rule.Application.Skill.markdown(text, repository: .init(owner: "rule-works", name: "kit"))
                #expect(markdown.contains("## Not judged"))
                #expect(markdown.contains("The public census states no class for rule-works/kit"))
                #expect(markdown.contains("rule-codes-architecture, rule-codes-forks"))
            }

            @Test func `an address that does not answer fails, and says no guidance was received`() {
                let checkout = Rule.Checkout(repository: .init(owner: "rule-codes", name: "kit"))
                let address = "file:///tmp/rule-skill-none-\(Swift.UInt.random(in: 0...Swift.UInt.max))/guidance.json"
                #expect {
                    try Rule.Application.Skill.asked(address, checkout: checkout)
                } throws: { error in
                    "\(error)".hasPrefix("no guidance was received: ")
                }
            }

            @Test func `a reply that is not an answer says no guidance was received`() {
                #expect {
                    try Rule.Application.Skill.markdown("<html>", repository: .init(owner: "a", name: "b"))
                } throws: { error in
                    "\(error)".hasPrefix("no guidance was received")
                }
            }
        }
    }
#endif
