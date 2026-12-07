public import Rule_Model

extension Rule.Sweep {
    /// What an xUnit report of `swift test --xunit-output` says of each test module: its test cases, XCTest's and
    /// Swift Testing's, those that failed, and the seconds of its longest test case. Tests of one run overlap, so
    /// a test case's time runs from its start to its end while others run, and times are not added.
    public struct XUnit: Swift.Sendable, Swift.Equatable {
        public var modules: [Swift.String: Module]

        public init(modules: [Swift.String: Module] = [:]) {
            self.modules = modules
        }

        /// The modules of the reports, read in order: a test case's module is its `classname` up to its first dot,
        /// and a `<failure` or `<error` counts against the test case before it.
        public init(reports: [Swift.String]) {
            var modules: [Swift.String: Module] = [:]
            for report in reports {
                var current: Swift.String?
                var rest = report[...]
                while let open = rest.firstIndex(of: "<") {
                    let tag = rest[open...]
                    let end = tag.firstIndex(of: ">") ?? tag.endIndex
                    let element = tag[..<end]
                    if element.hasPrefix("<testcase") {
                        let module = Self.attribute("classname", in: element).split(separator: ".").first.map(Swift.String.init) ?? ""
                        var entry = modules[module] ?? .init()
                        entry.tests += 1
                        if let time = Swift.Double(Self.attribute("time", in: element)) {
                            entry.longest = Swift.max(entry.longest, Swift.Int(time + 0.5))
                        }
                        modules[module] = entry
                        current = module
                    } else if element.hasPrefix("<failure") || element.hasPrefix("<error"), let module = current {
                        modules[module]?.failed += 1
                    }
                    rest = tag[tag.index(after: tag.startIndex)...]
                }
            }
            self.modules = modules
        }
    }
}

extension Rule.Sweep.XUnit {
    /// One test module's test cases, failures and longest test case, in whole seconds.
    public struct Module: Swift.Sendable, Swift.Equatable {
        public var tests: Swift.Int
        public var failed: Swift.Int
        public var longest: Swift.Int

        public init(tests: Swift.Int = 0, failed: Swift.Int = 0, longest: Swift.Int = 0) {
            self.tests = tests
            self.failed = failed
            self.longest = longest
        }
    }
}

extension Rule.Sweep.XUnit {

    /// The value of `name="…"` in an element, or empty.
    static func attribute(_ name: Swift.String, in element: Swift.Substring) -> Swift.Substring {
        guard let range = element.firstRange(of: " \(name)=\"") else { return "" }
        let value = element[range.upperBound...]
        return value[..<(value.firstIndex(of: "\"") ?? value.endIndex)]
    }
}
