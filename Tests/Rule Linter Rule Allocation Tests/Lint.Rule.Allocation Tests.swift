import Lint
import Linter_Rule_Test_Support
import Rule
import SwiftParser
import Testing

@testable import Rule_Linter_Rule_Allocation

enum `Lint.Rule Tests` {}

extension `Lint.Rule Tests` {
    @Suite
    struct `allocation Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `Lint.Rule Tests`.`allocation Tests` {
    static func rules(in repository: Rule.Repository.Coordinate?) -> [Lint.Rule] {
        [
            .`transform then reduce`(in: repository),
            .`sort then extreme`(in: repository),
            .`array of literal count`(in: repository),
            .`array of utf8 view`(in: repository),
            .`transform then join`(in: repository),
            .`append loop without reserve`(in: repository),
            .`split then pick`(in: repository),
            .`actor call in loop`(in: repository),
        ]
    }

    static func observe(_ rule: Lint.Rule, _ source: Swift::String, path: Swift::String) -> Lint.Rule.Observation {
        rule.observe(Lint.Source.parsed(from: source, file: path), .note)
    }

    static func observe(_ rule: Lint.Rule, _ control: Lint.Rule.Control) -> Lint.Rule.Observation {
        rule.observe(
            Lint.Source.parsed(
                from: control.source,
                file: control.path.underlying,
                types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                index: control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
            ),
            .note
        )
    }

    static let standards = Rule.Repository.Coordinate(name: "fips-180-4", layer: .standards)
}

extension `Lint.Rule Tests`.`allocation Tests`.Unit {
    @Test(arguments: [Rule.Layer.atoms, .molecules, .standards, .compositions])
    func `every control holds in a library layer`(layer: Rule.Layer) {
        let repository = Rule.Repository.Coordinate(name: "kernel", layer: layer)
        for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: repository) {
            for control in rule.controls {
                let observation = `Lint.Rule Tests`.`allocation Tests`.observe(rule, control)
                #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                #expect(observation.findings.allSatisfy { $0.severity == .note }, "\(control.id.underlying)")
            }
        }
    }

    @Test
    func `every rule is a note`() {
        for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: `Lint.Rule Tests`.`allocation Tests`.standards) {
            #expect(rule.severity.default == .note, "\(rule.id.underlying)")
        }
    }

    @Test
    func `the measured sites of fips-180-4 and binary are found`() {
        let schedule = "func digest() { var w = [UInt32](repeating: 0, count: 80); w[0] = 1 }"
        let decode = "func decode(_ text: String) { let bytes = Array(text.utf8); let inverse = [UInt8](repeating: 0xFF, count: 256); _ = (bytes, inverse) }"
        let repository = `Lint.Rule Tests`.`allocation Tests`.standards
        let literal = Lint.Rule.`array of literal count`(in: repository)
        let utf8 = Lint.Rule.`array of utf8 view`(in: repository)
        #expect(`Lint.Rule Tests`.`allocation Tests`.observe(literal, schedule, path: "Sources/FIPS 180-4/SHA1.swift").findings.count == 1)
        #expect(`Lint.Rule Tests`.`allocation Tests`.observe(literal, decode, path: "Sources/Binary/Base32.swift").findings.count == 1)
        #expect(`Lint.Rule Tests`.`allocation Tests`.observe(utf8, decode, path: "Sources/Binary/Base32.swift").findings.count == 1)
    }
}

extension `Lint.Rule Tests`.`allocation Tests`.`Edge Case` {
    @Test(arguments: [Rule.Layer.control, nil])
    func `tools and repositories without a layer are not judged`(layer: Rule.Layer?) {
        let repository = Rule.Repository.Coordinate(name: "rule", layer: layer)
        for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: repository) {
            let observation = `Lint.Rule Tests`.`allocation Tests`.observe(
                rule,
                "func f(_ s: Substring) -> Int { s.split(separator: \" \").count + [1].map { $0 }.count }",
                path: "Sources/Rule/Words.swift"
            )
            #expect(observation.applicability == .inapplicable, "\(rule.id.underlying)")
            #expect(observation.findings.isEmpty)
        }
    }

    @Test
    func `a macro target file without the import is not judged when a sibling has it`() {
        let rule = Lint.Rule.`transform then reduce`(in: `Lint.Rule Tests`.`allocation Tests`.standards)
        let control = Lint.Rule.Control(
            id: "macro sibling",
            source: "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }",
            path: "Sources/Kernel Macro/Derivation.swift",
            expectation: .clean,
            applicability: .inapplicable,
            files: ["Sources/Kernel Macro/Plugin.swift": "#if Syntax\nimport SwiftCompilerPlugin\n#endif\n"]
        )
        #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, control).applicability == .inapplicable)
    }

    @Test
    func `an append in a loop of an array declared elsewhere is not judged`() {
        let rule = Lint.Rule.`append loop without reserve`(in: `Lint.Rule Tests`.`allocation Tests`.standards)
        let source = "func f(_ out: inout [Int], _ xs: [Int]) { for x in xs { out.append(x) } }"
        #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
    }
}
