#if Command
    import Git
    import Rule
    import Testing

    extension Rule.Repository.Slug {
        @Suite struct Test {
            @Test func `owner/name reads as a slug and writes back the same`() {
                let slug = Rule.Repository.Slug("rule-codes/example")
                #expect(slug == Rule.Repository.Slug(owner: "rule-codes", name: "example"))
                #expect(slug?.description == "rule-codes/example")
            }

            @Test(arguments: ["", "example", "rule-codes/", "/example", "rule-codes/example/more"])
            func `a text that is not owner/name is no slug`(text: Swift.String) {
                #expect(Rule.Repository.Slug(text) == nil)
            }

            @Test(arguments: [("groue/GRDB.swift", "rule-forks/groue-GRDB.swift"), ("apple/swift-log", "rule-forks/apple-swift-log")])
            func `a fork is named for its source's owner and name, as the source spells both`(source: Swift.String, fork: Swift.String) {
                #expect(Rule.Repository.Slug(source)?.fork == Rule.Repository.Slug(fork))
            }

            @Test(
                arguments: [
                    ("apple/swift-nio", "Apache-2.0", "rule-forks/swift-nio"), ("Apple/swift-nio", nil, "rule-forks/swift-nio"),
                    ("groue/GRDB.swift", "MIT", "rule-forks/groue-GRDB.swift"), ("groue/GRDB.swift", nil, "rule-forks/groue-GRDB.swift"),
                    ("weichsel/Zip", "BSD-3-Clause", "rule-forks/Zip"), ("weichsel/Zip", "BSD-2-Clause", "rule-forks/weichsel-Zip"),
                ] as [(Swift.String, Swift.String?, Swift.String)]
            )
            func `a new fork of Apple's or of BSD-3 code is named without the owner`(source: Swift.String, licence: Swift.String?, fork: Swift.String) throws {
                let source = try #require(Rule.Repository.Slug(source))
                #expect(source.fork(licensed: licence).description == fork)
                #expect(source.forks.contains(source.fork(licensed: licence)))
            }
        }
    }
#endif
