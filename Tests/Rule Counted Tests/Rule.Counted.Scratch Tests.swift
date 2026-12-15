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
    func `a scratch manifest made with a path names the checkout and no URL of the counted package`() {
        let read = Rule.Counted.Manifest(Self.manifest)
        let scratch = Rule.Counted.Scratch.manifest(
            package: "kit",
            libraries: read.libraries,
            traits: ["Fast"],
            checkout: "/work/Kit-Checkout"
        )
        #expect(scratch.contains(".package(path: \"/work/Kit-Checkout\", traits: [\"Fast\"]),"))
        #expect(!scratch.contains("https://github.com/rule-codes/kit\""))
        #expect(scratch.contains(".product(name: \"Kit\", package: \"kit-checkout\"),"))
        #expect(scratch.contains(".package(url: \"https://github.com/rule-codes/benchmark\", branch: \"main\"),"))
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
