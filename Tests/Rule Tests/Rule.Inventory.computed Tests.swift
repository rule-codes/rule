#if Command
    import Rule
    import Testing

    @Suite struct `Rule.Inventory.computed Tests` {
        private static let placement: Swift.String = """
            {"owners": ["rule-codes"], "placement": [
              {"repository": "rule-codes/Docker", "class": "atom"},
              {"repository": "rule-codes/byte", "class": "composition"},
              {"repository": "rule-codes/unstated"},
              {"repository": "rule-codes/letter", "class": "composition"},
              {"repository": "rule-codes/ietf-rfc-3986", "class": "standard"},
              {"repository": "rule-codes/standard-library-extensions", "class": "extensions"},
              {"repository": "rule-works/shop", "class": "product"}
            ]}
            """

        private static let catalogue: Swift.String = """
            {"entries": [
              {"repository": "rule-codes/docker", "class": "atom", "computed": "composition"},
              {"repository": "rule-codes/byte", "class": "composition", "computed": "atom"},
              {"repository": "rule-codes/unstated", "computed": "atom"},
              {"repository": "rule-codes/letter", "class": "composition"},
              {"repository": "rule-codes/ietf-rfc-3986", "class": "standard", "computed": "composition"},
              {"repository": "rule-codes/standard-library-extensions", "class": "extensions", "computed": "atom"},
              {"repository": "rule-works/shop", "computed": "atom"}
            ]}
            """

        private func classed() throws -> Rule.Inventory {
            let text = try Rule.Inventory.computed(
                Swift.Array(Self.placement.utf8),
                by: Swift.Array(Self.catalogue.utf8)
            )
            return try .init(Swift.Array(text.utf8))
        }

        @Test func `a library has the class census computed, whatever is stated`() throws {
            let inventory = try classed()
            #expect(inventory["rule-codes/docker"]?.kind == "composition")
            #expect(inventory["rule-codes/byte"]?.kind == "atom")
            #expect(inventory["rule-codes/unstated"]?.kind == "atom")
        }

        @Test func `a library census computed no class for has none`() throws {
            let letter = try classed()["rule-codes/letter"]
            let row = try #require(letter)
            #expect(row.kind == nil)
        }

        @Test func `a standard, an extensions package and a product keep their stated class`() throws {
            let inventory = try classed()
            #expect(inventory["rule-codes/ietf-rfc-3986"]?.kind == "standard")
            #expect(inventory["rule-codes/standard-library-extensions"]?.kind == "extensions")
            #expect(inventory["rule-works/shop"]?.kind == "product")
        }

        @Test func `a catalogue with no entries is refused, not read as no class`() {
            #expect(throws: Rule.Error.self) {
                try Rule.Inventory.computed(Swift.Array(Self.placement.utf8), by: Swift.Array("{}".utf8))
            }
        }
    }
#endif
