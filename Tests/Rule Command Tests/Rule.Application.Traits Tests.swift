#if Command
    import Rule
    import Rule_Linter_Rule_Manifest
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Traits {
        @Suite struct Test {
            static let manifest = """
                let package = Package(
                    name: "film",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/picture", branch: "main", traits: ["PNG", "Coder"]),
                        .package(url: "https://github.com/rule-codes/sound", branch: "main"),
                        .package(url: "https://github.com/rule-codes/path", branch: "main"),
                    ],
                    targets: []
                )
                """

            static let census = """
                {"traits":[\
                {"package":"rule-codes/film","dependency":"picture","from":"rule-codes/picture","named":["PNG","Coder"],\
                "required":[{"product":"Picture PNG","target":"Picture PNG","traits":["PNG"],"named":true},\
                {"product":"Picture Metal","target":"Picture Metal","traits":["Metal"],"named":false}],\
                "unneeded":["Coder"]},\
                {"package":"rule-codes/film","dependency":"sound","from":"rule-codes/sound","named":["default"],\
                "required":[{"product":"Sound File","target":"Sound File","traits":["File"],"named":false}],"unneeded":[]},\
                {"package":"rule-codes/film","dependency":"path","from":"rule-codes/path","named":["default"],\
                "required":[],"unneeded":[]},\
                {"package":"rule-codes/film/Examples","dependency":"picture","from":"rule-codes/picture","named":[],\
                "required":[],"unneeded":["PNG"]}]}
                """
        }
    }

    extension Rule.Application.Traits.Test {
        @Test
        func `the missing trait is added and the unneeded one removed`() throws {
            let (text, lines) = try Rule.Application.Traits.repaired(Self.manifest, census: Self.census, package: "rule-codes/film")
            #expect(text.contains(#".package(url: "https://github.com/rule-codes/picture", branch: "main", traits: ["PNG", "Metal"]),"#))
            #expect(lines == ["rule codes traits: rule-codes/film: picture: added Metal, removed Coder", "rule codes traits: rule-codes/film: sound: added File"])
        }

        @Test
        func `a declaration without traits keeps its default traits`() throws {
            let (text, _) = try Rule.Application.Traits.repaired(Self.manifest, census: Self.census, package: "rule-codes/film")
            #expect(text.contains(#".package(url: "https://github.com/rule-codes/sound", branch: "main", traits: ["default", "File"]),"#))
            #expect(text.contains(#".package(url: "https://github.com/rule-codes/path", branch: "main"),"#))
        }

        @Test
        func `a second run changes nothing`() throws {
            let (once, _) = try Rule.Application.Traits.repaired(Self.manifest, census: Self.census, package: "rule-codes/film")
            let (twice, lines) = try Rule.Application.Traits.repaired(once, census: Self.census, package: "rule-codes/film")
            #expect(twice == once)
            #expect(lines == ["rule codes traits: rule-codes/film: every declaration names its derived traits"])
        }

        @Test
        func `a nested manifest reads only its own rows`() throws {
            let derivation = try Rule.Application.Traits.derivation(Self.census, package: "rule-codes/film/Examples")
            #expect(derivation.dependencies.map(\.identity) == ["picture"])
            #expect(derivation.dependencies.first?.unneeded == ["PNG"])
        }

        @Test
        func `an answer that is not JSON is refused`() {
            #expect(throws: Rule.Error.self) {
                _ = try Rule.Application.Traits.derivation("not json", package: "rule-codes/film")
            }
        }
    }
#endif
