import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_Structure

extension `Lint.Rule Tests` {
    @Suite
    struct `empty source file Tests` {
        @Suite struct Unit {}
        @Suite struct Integration {}
    }
}

extension `Lint.Rule Tests`.`empty source file Tests` {
    static func parsed(_ source: Swift::String, file: Swift::String = "Sources/X/exports.swift") -> Lint.Source.Parsed {
        Lint.Source.parsed(from: source, file: file)
    }
}

extension `Lint.Rule Tests`.`empty source file Tests`.Unit {
    @Test
    func `a file of white space is flagged and a file of code is not`() {
        let rule = Lint.Rule.`empty source file`
        #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed(""), .warning).findings.count == 1)
        #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("\n \t\n"), .warning).findings.count == 1)
        #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("import X\n"), .warning).findings.isEmpty)
        #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("// note\n"), .warning).findings.isEmpty)
        #expect(
            rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("", file: "Package.swift"), .warning)
                .findings.isEmpty
        )
    }
}

extension `Lint.Rule Tests`.`empty source file Tests`.Integration {
    @Test
    func `repair deletes an empty file and keeps a file of code`() {
        let rule = Lint.Rule.`empty source file`
        let empty = `Lint.Rule Tests`.`empty source file Tests`.parsed("\n")
        #expect(rule.repair(empty) == .edits([.delete(path: empty.path)]))
        #expect(rule.repair(`Lint.Rule Tests`.`empty source file Tests`.parsed("let x = 1\n")) == .unchanged)
    }
}
