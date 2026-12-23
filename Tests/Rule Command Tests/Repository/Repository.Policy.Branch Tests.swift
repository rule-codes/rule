#if Command
    import Byte
    import Git
    import Package_Manager
    import Package_Manager_Model
    import Rule
    import Rule_Command
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Branch {
        @Suite
        struct Test {
            @Test
            func `only a repository of rule-codes has a coordinate`() {
                #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.description == "rule-codes/buffer")
                #expect(Rule.Repository.Coordinate(.init(owner: "coenttb", name: "bool")) == nil)
                #expect(Rule.Repository.Coordinate(.init(owner: "apple", name: "swift-syntax")) == nil)
            }

            @Test
            func `only non-main Rule branches refuse`() {
                let dependencies: [Package.Manifest.Dependency.Repository] = [
                    .init(
                        url: Package.Manifest.Dependency.Location("https://github.com/rule-forks/alpha")!,
                        branch: "feature/x",
                        document: "Package.swift"
                    ),
                    .init(
                        url: Package.Manifest.Dependency.Location("https://github.com/rule-forks/beta")!,
                        branch: "main",
                        document: "Package.swift"
                    ),
                    .init(
                        url: Package.Manifest.Dependency.Location("https://github.com/elsewhere/swift-gamma.git")!,
                        branch: "feature/x",
                        document: "Package.swift"
                    ),
                ]

                let findings = Rule.Repository.Policy.Branch.findings(
                    in: dependencies,
                    organizations: ["rule-forks"]
                )

                #expect(
                    findings == [
                        .init(
                            document: "Package.swift",
                            url: Package.Manifest.Dependency.Location("https://github.com/rule-forks/alpha")!,
                            branch: "feature/x"
                        )
                    ]
                )
            }
        }
    }

    extension Rule.Repository.Policy.Branch.Test {
        @Test
        func `a repository lints under the kind it states, in any organization`() {
            #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), kind: .atom)?.kind == .atom)
            #expect(Rule.Repository.Coordinate.bundle(kind: "standard") == "rule")
            #expect(Rule.Repository.Coordinate.bundle(kind: "atom") == "rule")
            #expect(Rule.Repository.Coordinate.bundle(kind: "extensions") == "rule")
            #expect(Rule.Repository.Coordinate.bundle(kind: "fork") == "rule")
            #expect(Rule.Repository.Coordinate.bundle(kind: "composition") == "rule")
            #expect(Rule.Repository.Coordinate.bundle(kind: "product") == "product")
            #expect(Rule.Repository.Coordinate.bundle(kind: "instance") == "product")
            #expect(Rule.Repository.Coordinate.bundle(kind: "host") == "product")
            #expect(Rule.Repository.Coordinate.bundle(kind: "house") == "product")
            #expect(Rule.Repository.Coordinate.bundle(kind: "film") == "product")
            #expect(Rule.Repository.Coordinate.bundle(kind: "statute-composition") == "product")
        }

        @Test
        func `a repository that states no library kind has none`() {
            #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.kind == nil)
            #expect(Rule.Repository.Coordinate.bundle(kind: "") == "rule")
            #expect(Rule.Repository.Coordinate.bundle(kind: "control") == "rule")
        }

        @Test
        func `every kind reads back from its name`() {
            for kind in Rule.Kind.allCases {
                #expect(Rule.Kind(name: kind.name) == kind)
            }
            #expect(Rule.Kind(name: "fork") == nil)
            #expect(Rule.Kind(name: "") == nil)
        }
    }
#endif
