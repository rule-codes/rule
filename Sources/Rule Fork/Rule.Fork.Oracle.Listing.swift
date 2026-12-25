#if Command
    package import Rule
    package import Rule_Sweep

    extension Rule.Fork.Oracle {
        package struct Listing: Swift.Sendable, Swift.Equatable {
            package var tests: [Swift.String]

            package init(tests: [Swift.String]) {
                self.tests = tests
            }
        }
    }

    extension Rule.Fork.Oracle.Listing {
        package init(output: Swift.String) {
            var seen: Swift.Set<Swift.String> = []
            let lines = output.split(whereSeparator: \.isNewline).map(Swift.String.init)
            self.init(tests: lines.filter { Self.names(test: $0) && seen.insert($0).inserted })
        }

        package func missing(in reports: [Swift.String]) -> Self {
            let reported = Swift.Set(Rule.Sweep.XUnit.tests(in: reports).map(Self.dotted))
            return .init(tests: tests.filter { !reported.contains(Self.dotted($0)) })
        }

        package var halves: [Self] {
            guard tests.count > 1 else { return tests.isEmpty ? [] : [self] }
            let middle = tests.count / 2
            return [.init(tests: .init(tests[..<middle])), .init(tests: .init(tests[middle...]))]
        }

        package var filters: [Swift.String] {
            tests.flatMap { ["--filter", "^\(Self.escaped($0))(/|$)"] }
        }

        package func failures(message: Swift.String) -> [Rule.Sweep.XUnit.Failure] {
            tests.map { test in
                let (suite, name) = Self.parts(of: test)
                return .init(suite: suite, name: name, message: message)
            }
        }

        package func tally(
            of targets: [Swift.String],
            reports: [Swift.String],
            ended: [Rule.Sweep.XUnit.Failure],
            failures: [Rule.Sweep.XUnit.Failure]
        ) -> Swift.String {
            let modules = Swift.Set(targets.map(Rule.Module.name(of:)))
            let counted = Rule.Sweep.XUnit(reports: reports).modules.filter { modules.contains($0.key) }.values
            let lost = ended.count { modules.contains(Self.module(of: $0.suite)) }
            let ran = counted.reduce(lost) { $0 + $1.tests }
            let unpassed = counted.reduce(lost) { $0 + $1.failed }
            let failed = failures.count { modules.contains(Self.module(of: $0.suite)) }
            let skipped = counted.reduce(0) { $0 + $1.skipped }
            let listed = tests.count { modules.contains(Self.module(of: $0)) }
            return "\(listed) listed, \(ran) ran, \(ran - unpassed - skipped) passed, \(failed) failed, \(skipped) skipped, \(unpassed - failed) not measured"
        }

        static func names(test line: Swift.String) -> Swift.Bool {
            let extended = line.hasPrefix("(extension in ")
            guard extended || line.first.map({ $0.isLetter || $0 == "_" }) == true, let dot = line.firstIndex(of: ".") else { return false }
            guard extended || !line[..<dot].contains(where: { " :/".contains($0) }) else { return false }
            return line.hasSuffix(")") || (line.contains("/") && !line.contains(" "))
        }

        static func module(of test: Swift.String) -> Swift.String {
            Swift.String(test.prefix { $0 != "." && $0 != "/" })
        }

        static func dotted(_ test: Swift.String) -> Swift.String {
            test.replacing("/", with: ".")
        }

        static func escaped(_ test: Swift.String) -> Swift.String {
            test.reduce(into: "") { text, character in
                if "\\^$.|?*+()[]{}".contains(character) { text.append("\\") }
                text.append(character)
            }
        }

        static func parts(of test: Swift.String) -> (suite: Swift.String, name: Swift.String) {
            var quoted = false
            var last: Swift.String.Index?
            for index in test.indices {
                if test[index] == "`" { quoted.toggle() }
                if test[index] == "/", !quoted { last = index }
            }
            guard let cut = last ?? test.firstIndex(of: ".") else { return ("", test) }
            return (dotted(Swift.String(test[..<cut])), Swift.String(test[test.index(after: cut)...]))
        }
    }
#endif
