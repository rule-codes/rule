#if Command
    package import JSON
    import Rule

    extension Rule.Fork.Eval {
        package struct Step: Swift.Sendable, Swift.Hashable {
            package var name: Swift.String
            package var passed: Swift.Bool
            package var seconds: Swift.Int
            package var tests: Swift.Int?

            package init(name: Swift.String, passed: Swift.Bool, seconds: Swift.Int, tests: Swift.Int? = nil) {
                self.name = name
                self.passed = passed
                self.seconds = seconds
                self.tests = tests
            }
        }
    }

    extension Rule.Fork.Eval.Step {
        package var json: JSON {
            var fields: [(Swift.String, JSON)] = [("name", .string(name)), ("passed", .bool(passed)), ("seconds", .number(seconds))]
            if let tests { fields.append(("tests", .number(tests))) }
            return .object(fields)
        }

        package static func tests(in output: Swift.String) -> Swift.Int? {
            var swiftTesting: Swift.Int?
            var xctest: Swift.Int?
            for line in output.split(separator: "\n") {
                if let count = Self.number(after: "Test run with ", in: line) { swiftTesting = (swiftTesting ?? 0) + count }
                if let count = Self.number(after: "Executed ", in: line) { xctest = Swift.max(xctest ?? 0, count) }
            }
            guard swiftTesting != nil || xctest != nil else { return nil }
            return (swiftTesting ?? 0) + (xctest ?? 0)
        }

        private static func number(after marker: Swift.String, in line: Swift.Substring) -> Swift.Int? {
            guard let found = line.firstRange(of: marker) else { return nil }
            return Swift.Int(line[found.upperBound...].prefix { $0.isNumber })
        }
    }
#endif
