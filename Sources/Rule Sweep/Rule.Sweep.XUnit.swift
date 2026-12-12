public import Rule

extension Rule.Sweep {
    public struct XUnit: Swift.Sendable, Swift.Equatable {
        public var modules: [Swift.String: Module]

        public init(modules: [Swift.String: Module] = [:]) {
            self.modules = modules
        }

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

    static func attribute(_ name: Swift.String, in element: Swift.Substring) -> Swift.Substring {
        guard let range = element.firstRange(of: " \(name)=\"") else { return "" }
        let value = element[range.upperBound...]
        return value[..<(value.firstIndex(of: "\"") ?? value.endIndex)]
    }
}
