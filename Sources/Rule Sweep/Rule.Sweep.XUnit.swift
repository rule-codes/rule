#if Command
    package import Rule

    extension Rule.Sweep {
        package struct XUnit: Swift.Sendable, Swift.Equatable {
            package var modules: [Swift.String: Module]

            package init(modules: [Swift.String: Module] = [:]) {
                self.modules = modules
            }

            package init(reports: [Swift.String]) {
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
                        } else if element.hasPrefix("<skipped"), let module = current {
                            modules[module]?.skipped += 1
                        }
                        rest = tag[tag.index(after: tag.startIndex)...]
                    }
                }
                self.modules = modules
            }
        }
    }

    extension Rule.Sweep.XUnit {
    }

    extension Rule.Sweep.XUnit {
        static func attribute(_ name: Swift.String, in element: Swift.Substring) -> Swift.Substring {
            guard let range = element.firstRange(of: " \(name)=\"") else { return "" }
            let value = element[range.upperBound...]
            return value[..<(value.firstIndex(of: "\"") ?? value.endIndex)]
        }
    }
#endif
