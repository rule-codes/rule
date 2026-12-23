#if Command
    import Rule
    import Rule_Counted
    import Testing

    @testable import Rule_Command

    @Test
    func `coverage counts a library function under a trait of the package`() {
        let manifest = """
            let package = Package(
                name: "kit",
                products: [.library(name: "Kit", targets: ["Kit"])],
                traits: [.trait(name: "SomeTrait")],
                targets: [.target(name: "Kit")]
            )
            """
        let source = """
            #if SomeTrait
            public func linked() -> Int { 1 }
            #endif
            """
        let traits = Swift.Set(Rule::Rule.Counted.Manifest(manifest).traits)
        #expect(traits == ["SomeTrait"])
        let declarations = Rule::Rule.Counted.declarations(in: source, traits: traits)
        #expect(declarations.map(\.spelled) == ["linked()"])
        #expect(declarations.map(\.condition) == ["(true)"])
        #expect(Rule::Rule.Counted.Platform.absent(declarations, decided: ["(true)": true]).isEmpty)
    }

    @Test
    func `coverage runs the tests of the package under Tests beside the package's own`() {
        let both = Rule.Application.Coverage.suites(manifest: ".testTarget(", nested: true, build: "/b")
        #expect(both.map(\.package) == [".", "Tests"])
        #expect(both.last?.arguments == ["--package-path", "Tests", "--scratch-path", "/b/tests"])
        #expect(Rule.Application.Coverage.suites(manifest: ".target(", nested: true, build: "/b").map(\.package) == ["Tests"])
        #expect(Rule.Application.Coverage.suites(manifest: ".target(", nested: false, build: "/b").map(\.package) == ["."])
    }
#endif
