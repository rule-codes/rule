#if Command
    import Cardinal
    import Git
    import Rule
    import Testing

    extension Rule.Inventory {
        @Suite struct Test {
            static let document = """
                {"placement": [
                  {"repository": "rule-codes/byte", "owner": "rule-codes", "visibility": "public", "archived": false,
                   "class": "atom", "vendor": "Stripe", "clash": "Stripe's own iOS SDK", "readme": "E", "platforms": ["apple", "linux"], "embedded-target": "Byte",
                   "ci": "per-issue", "depth": 0,
                   "later": [{"document": "RFC 9846", "follows": false, "reason": "Peers still speak it."}]},
                  {"repository": "rule-forks/swift-case-paths", "owner": "rule-forks", "visibility": "public",
                   "archived": true, "class": "fork", "upstream": "https://github.com/pointfreeco/swift-case-paths",
                   "matches": "1.7.0"},
                  {"repository": "coenttb/notes", "owner": "coenttb", "visibility": "public", "archived": false, "class": null},
                  {"repository": "rule-codes/posix", "owner": "rule-codes", "visibility": "public", "archived": false,
                   "class": "composition", "platform": true}
                ]}
                """

            @Test func `a row holds every key the document states`() throws {
                let inventory = try Rule.Inventory(Swift.Array(Self.document.utf8))
                #expect(
                    inventory["rule-codes/byte"]
                        == .init(
                            repository: .init(owner: "rule-codes", name: "byte"),
                            owner: "rule-codes",
                            kind: "atom",
                            readme: "E",
                            platforms: ["apple", "linux"],
                            embeddedTarget: "Byte",
                            ci: "per-issue",
                            depth: 0,
                            vendor: "Stripe",
                            clash: "Stripe's own iOS SDK",
                            later: [.init(document: "RFC 9846", follows: false, reason: "Peers still speak it.")]
                        )
                )
                let fork = try #require(inventory["rule-forks/swift-case-paths"])
                #expect(fork.archived)
                #expect(fork.upstream == "https://github.com/pointfreeco/swift-case-paths")
                #expect(fork.matches == "1.7.0")
                #expect(fork.platforms.isEmpty)
            }

            @Test func `a repository is matched without regard to case`() throws {
                let inventory = try Rule.Inventory(Swift.Array(Self.document.utf8))
                #expect(inventory["Rule-Codes/Byte"]?.kind == "atom")
            }

            @Test func `a platform package is stated, and absent is not one`() throws {
                let inventory = try Rule.Inventory(Swift.Array(Self.document.utf8))
                #expect(try #require(inventory["rule-codes/posix"]).platform)
                #expect(try #require(inventory["rule-codes/byte"]).platform == false)
            }

            @Test func `a null class is no class`() throws {
                let inventory = try Rule.Inventory(Swift.Array(Self.document.utf8))
                #expect(try #require(inventory["coenttb/notes"]).kind == nil)
            }

            @Test func `a repository the document does not hold has no row`() throws {
                #expect(try Rule.Inventory(Swift.Array(Self.document.utf8))["coenttb/private-product"] == nil)
            }

            @Test func `a document without a placement array is refused`() {
                #expect(throws: Rule.Error.self) { try Rule.Inventory(Swift.Array(#"{"rows": []}"#.utf8)) }
                #expect(throws: Rule.Error.self) { try Rule.Inventory(Swift.Array("not json".utf8)) }
                #expect(throws: Rule.Error.self) { try Rule.Inventory(Swift.Array(#"{"placement": [{"class": "atom"}]}"#.utf8)) }
            }

            @Test func `a later document without its reason is refused`() {
                let row = #"{"placement": [{"repository": "rule-codes/byte", "later": [{"document": "RFC 9846", "follows": false}]}]}"#
                #expect(throws: Rule.Error.self) { try Rule.Inventory(Swift.Array(row.utf8)) }
            }
        }
    }
#endif
