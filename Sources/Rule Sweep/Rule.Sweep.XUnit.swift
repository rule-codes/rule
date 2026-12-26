#if Command
    package import Rule

    extension Rule.Sweep {
        package struct XUnit: Swift.Sendable, Swift.Equatable {
            package var modules: [Swift.String: Module]

            package init(modules: [Swift.String: Module] = [:]) {
                self.modules = modules
            }

            package init(
                reports: [Swift.String],
                by key: (_ classname: Swift.Substring) -> Swift.String = { Swift.String($0.prefix { $0 != "." }) }
            ) {
                var modules: [Swift.String: Module] = [:]
                for report in reports {
                    var current: Swift.String?
                    var isFailed = false
                    Self.elements(in: report) { element, _ in
                        if element.hasPrefix("<testcase") {
                            isFailed = false
                            let module = key(Self.plain(Self.attribute("classname", in: element))[...])
                            var entry = modules[module] ?? .init()
                            entry.tests += 1
                            if let time = Swift.Double(Self.attribute("time", in: element)) {
                                entry.longest = Swift.max(entry.longest, Swift.Int(time + 0.5))
                            }
                            modules[module] = entry
                            current = module
                        } else if element.hasPrefix("<failure") || element.hasPrefix("<error"), let module = current, !isFailed {
                            isFailed = true
                            modules[module]?.failed += 1
                        } else if element.hasPrefix("<skipped"), let module = current {
                            modules[module]?.skipped += 1
                        }
                    }
                }
                self.modules = modules
            }
        }
    }

    extension Rule.Sweep.XUnit {
        package static func outcomes(in reports: [Swift.String]) -> [Swift.String: Swift.Bool] {
            var passed: [Swift.String: Swift.Bool] = [:]
            for report in reports {
                var current: Swift.String?
                elements(in: report) { element, _ in
                    if element.hasPrefix("<testcase") {
                        let test = "\(plain(attribute("classname", in: element)))/\(plain(attribute("name", in: element)))"
                        passed[test] = passed[test] ?? true
                        current = test
                    } else if element.hasPrefix("<failure") || element.hasPrefix("<error"), let test = current {
                        passed[test] = false
                    } else if element.hasPrefix("<skipped"), let test = current {
                        passed[test] = nil
                    }
                }
            }
            return passed
        }

        package static func tests(in reports: [Swift.String]) -> Swift.Set<Swift.String> {
            var tests: Swift.Set<Swift.String> = []
            for report in reports {
                elements(in: report) { element, _ in
                    guard element.hasPrefix("<testcase") else { return }
                    tests.insert("\(plain(attribute("classname", in: element)))/\(plain(attribute("name", in: element)))")
                }
            }
            return tests
        }

        static func elements(in report: Swift.String, _ each: (_ element: Swift.Substring, _ after: Swift.Substring) -> Void) {
            var rest = report[...]
            while let open = rest.firstIndex(of: "<") {
                let tag = rest[open...]
                let end = tag.firstIndex(of: ">") ?? tag.endIndex
                each(tag[..<end], end < tag.endIndex ? tag[tag.index(after: end)...] : tag[tag.endIndex...])
                rest = tag[tag.index(after: tag.startIndex)...]
            }
        }

        static func attribute(_ name: Swift.String, in element: Swift.Substring) -> Swift.Substring {
            guard let range = element.firstRange(of: " \(name)=\"") else { return "" }
            let value = element[range.upperBound...]
            return value[..<(value.firstIndex(of: "\"") ?? value.endIndex)]
        }
    }
#endif
