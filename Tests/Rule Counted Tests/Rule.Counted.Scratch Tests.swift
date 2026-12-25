#if Command
    import Package
    import Rule
    import Rule_Counted
    import Testing

    @Suite
    struct `Rule.Counted.Scratch Tests` {
        static let manifest = """
            let package = Package(
                name: "kit",
                products: [
                    .library(name: "Kit", targets: ["Kit"]),
                    .library(name: "Kit Test Support", targets: ["Kit Test Support"]),
                ],
                targets: [
                    .target(name: "Kit"),
                    .target(name: "Kit Test Support", path: "Tests/Kit Test Support"),
                ]
            )
            """

        @Test
        func `a target is taken from the library that is not dynamic, though the dynamic one is listed first`() {
            let read = Rule.Counted.Manifest(
                """
                let package = Package(
                    name: "kit",
                    products: [
                        .library(name: "_KitDynamic", type: .dynamic, targets: ["Kit", "Kit Core"]),
                        .library(name: "Kit", targets: ["Kit"]),
                    ]
                )
                """
            )
            #expect(read.libraries.map(\.product) == ["Kit", "_KitDynamic"])
            #expect(read.libraries.map(\.target) == ["Kit", "Kit Core"])
        }

        @Test
        func `a checkout is counted in edit mode, at the location its origin names, so the package has one location`() {
            for remote in [
                "https://github.com/rule-works/kit.git\n", "git@github.com:rule-works/kit.git", "http://proxy@127.0.0.1:4311/git/rule-works/kit",
            ] {
                #expect(Rule.Counted.Scratch.location(ofRemote: remote) == "https://github.com/rule-works/kit")
            }
            #expect(Rule.Counted.Scratch.location(ofRemote: "") == nil)
            let read = Rule.Counted.Manifest(Self.manifest)
            let scratch = Rule.Counted.Scratch.manifest(
                package: "kit",
                libraries: read.libraries,
                traits: ["Fast"],
                location: "https://github.com/rule-works/kit"
            )
            #expect(scratch.contains(".package(url: \"https://github.com/rule-works/kit\", branch: \"main\", traits: [\"Fast\"]),"))
            #expect(!scratch.contains(".package(path:"))
            #expect(!scratch.contains("rule-codes/kit"))
            #expect(scratch.contains(".product(name: \"Kit\", package: \"kit\"),"))
            #expect(scratch.contains(".package(url: \"https://github.com/rule-codes/benchmark\", branch: \"main\"),"))
            let unpushed = Rule.Counted.Scratch.manifest(package: "kit", libraries: read.libraries, checkout: "/work/Kit")
            #expect(unpushed.contains(".package(path: \"/work/Kit\"),"))
            #expect(!unpushed.contains("github.com/rule-codes/kit"))
            let edit = Rule.Counted.Scratch.edit(package: "kit", checkout: "/work/Kit-Checkout", scratch: "/w/allocations")
            #expect(edit.edit == ["swift", "package", "--package-path", "/w/allocations", "edit", "kit", "--path", "/work/Kit-Checkout"])
            #expect(edit.unedit == ["swift", "package", "--package-path", "/w/allocations", "unedit", "--force", "kit"])
        }

        @Test
        func `the scratch test target takes each Test Support product of the counted package`() {
            let read = Rule.Counted.Manifest(Self.manifest)
            #expect(read.support == ["Kit Test Support"])
            #expect(read.libraries.map(\.target) == ["Kit"])
            let scratch = Rule.Counted.Scratch.manifest(package: "kit", libraries: read.libraries, support: read.support)
            #expect(scratch.contains(".product(name: \"Kit Test Support\", package: \"kit\"),"))
            #expect(scratch.contains(".package(url: \"https://github.com/rule-codes/kit\", branch: \"main\"),"))
        }

        @Test
        func `a record in plain form names its declaration, and overloads need their signature`() {
            let source = """
                extension `Kit Core`.Picker {
                    public init(selected: Int) {}
                    public init(selected: String) {}
                    public func pick(_ index: Swift.Int) -> Int { index }
                }
                """
            let declarations = Rule.Counted.declarations(in: source).map {
                Rule.Counted.Declaration(
                    kind: $0.kind,
                    owner: "`Kit Core`.Picker",
                    name: $0.name,
                    parameters: $0.parameters,
                    result: $0.result
                )
            }
            let entries = Rule.Counted.entries(
                recorded: ["Kit Core.Picker.init(selected: Swift.Int)", "Kit Core.Picker.pick(_:)", "Kit Core.Picker.init(selected:)"],
                in: declarations
            )
            #expect(entries["Kit Core.Picker.init(selected: Swift.Int)"] == "`Kit Core`.Picker.init(selected: Int)")
            #expect(entries["Kit Core.Picker.pick(_:)"] == "`Kit Core`.Picker.pick(_:)")
            #expect(entries["Kit Core.Picker.init(selected:)"] == "Kit Core.Picker.init(selected:)")
        }
    }
#endif
