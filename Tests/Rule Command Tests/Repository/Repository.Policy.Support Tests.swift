#if Command
    import Byte
    import Package_Manager
    import Package_Manager_Model
    import Rule
    import Rule_Command
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Support {
        @Suite
        struct Test {
            @Test
            func `allows supported and upstream Test Support dependencies`() {
                let evaluation = Package.Manifest.Evaluation(
                    name: "Example",
                    toolsVersion: .init(major: 6, minor: 3, patch: 0),
                    products: [
                        .init(name: "Example", kind: .library(.automatic), targets: ["Example"])
                    ],
                    targets: [
                        .init(
                            name: "Example Test Support",
                            kind: .regular,
                            dependencies: [
                                .target(name: "Example"),
                                .product(
                                    name: "Upstream Test Support",
                                    package: "upstream"
                                ),
                            ]
                        )
                    ]
                )

                #expect(Rule.Repository.Policy.Support.findings(in: evaluation).isEmpty)
            }

            @Test
            func `allows a product of another package`() {
                let evaluation = Package.Manifest.Evaluation(
                    name: "Example",
                    toolsVersion: .init(major: 6, minor: 3, patch: 0),
                    products: [
                        .init(name: "Example", kind: .library(.automatic), targets: ["Example"])
                    ],
                    targets: [
                        .init(
                            name: "Example Test Support",
                            kind: .regular,
                            dependencies: [
                                .product(name: "Foreign Runtime", package: "foreign")
                            ]
                        )
                    ]
                )

                #expect(Rule.Repository.Policy.Support.findings(in: evaluation).isEmpty)
            }

            @Test
            func `reports an own target that no product holds`() {
                let evaluation = Package.Manifest.Evaluation(
                    name: "Example",
                    toolsVersion: .init(major: 6, minor: 3, patch: 0),
                    products: [
                        .init(name: "Example", kind: .library(.automatic), targets: ["Example"])
                    ],
                    targets: [
                        .init(
                            name: "Example Test Support",
                            kind: .regular,
                            dependencies: [
                                .target(name: "Example Internal"),
                                .byName("Example Helpers"),
                            ]
                        )
                    ]
                )

                #expect(
                    Rule.Repository.Policy.Support.findings(in: evaluation) == [
                        .init(target: "Example Test Support", dependency: "Example Helpers"),
                        .init(target: "Example Test Support", dependency: "Example Internal"),
                    ]
                )
            }
        }
    }
#endif
