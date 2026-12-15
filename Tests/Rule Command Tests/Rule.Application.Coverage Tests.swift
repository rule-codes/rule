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
