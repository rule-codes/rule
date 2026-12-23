#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Conformances {
        @Suite struct Test {
            @Test func `a conformance probe turns on every trait that the package names`() throws {
                let traits = try Rule.Application.Conformances.traits(
                    dumped: #"{"traits":[{"name":"default","enabledTraits":[]},{"name":"Serializer"},{"name":"Coder"}]}"#
                )
                #expect(traits == ["Coder", "Serializer"])
                let manifest = Rule.Application.Conformances.manifest(dependency: "/p/pair", products: ["Pair"], traits: traits)
                #expect(manifest.contains(#".package(path: "/p/pair", traits: ["Coder", "Serializer"]),"#))
                #expect(Rule.Application.Conformances.manifest(dependency: "/p/pair", products: ["Pair"]).contains(#".package(path: "/p/pair"),"#))
            }
        }
    }
#endif
