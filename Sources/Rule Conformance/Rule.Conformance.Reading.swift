#if Command
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Conformance {
        package struct Reading: Sendable {
            package var subjects: [Subject]
            package var shapes: [Swift.String: [Swift.String]?]
            package var extensions: [Extension]
            package var requirements: [Swift.String: [Swift.String]]
            package var classes: [Swift.String: Swift.String]

            package init(
                subjects: [Subject] = [],
                shapes: [Swift.String: [Swift.String]?] = [:],
                extensions: [Extension] = [],
                requirements: [Swift.String: [Swift.String]] = [:],
                classes: [Swift.String: Swift.String] = [:]
            ) {
                self.subjects = subjects
                self.shapes = shapes
                self.extensions = extensions
                self.requirements = requirements
                self.classes = classes
            }
        }
    }

    extension Rule.Conformance.Reading {
        package init(_ text: Swift.String, file: Swift.String) {
            let reader = Rule.Conformance.Reader(file: file, viewMode: .sourceAccurate)
            reader.walk(Parser.parse(source: text))
            self = reader.reading
        }

        package mutating func merge(_ other: Self) {
            subjects += other.subjects
            shapes.merge(other.shapes) { first, _ in first }
            extensions += other.extensions
            requirements.merge(other.requirements) { first, _ in first }
            classes.merge(other.classes) { first, _ in first }
        }

        package var resolved: [Rule.Conformance.Subject] {
            subjects.filter(\.inhabited).map { subject in
                var subject = subject
                for written in extensions where written.type == subject.key {
                    subject.declared.formUnion(written.protocols)
                    if written.sendableWritten { subject.sendableWritten = true }
                }
                return subject
            }
        }

        package func expression(of subject: Rule.Conformance.Subject, module: Swift.String) -> Swift.String? {
            let parts = Rule.Conformance.parts(subject.name)
            var written: [Swift.String] = []
            for (index, part) in parts.enumerated() {
                let key = Rule.Conformance.key(parts[...index].joined(separator: "."))
                let given: [Swift.String]
                if let shape = shapes[key] {
                    guard let shape else { return nil }
                    given = requirements[key]?.map(argument(meeting:)) ?? shape.map { _ in "Swift.Int" }
                } else if part.contains("<") {
                    given = []
                } else {
                    given = (Rule.Conformance.standard[key] ?? 0) > 0 ? Swift.Array(repeating: "Swift.Int", count: Rule.Conformance.standard[key] ?? 0) : []
                }
                written.append(given.isEmpty ? part : part + "<" + given.joined(separator: ", ") + ">")
            }
            let first = parts.first.map(Rule.Conformance.key) ?? ""
            let qualified = shapes[first] != nil && first != module ? "\(module)::" : ""
            return qualified + written.joined(separator: ".")
        }

        package func argument(meeting required: Swift.String) -> Swift.String {
            let names = required.split(separator: "&").map { Rule.Conformance.key(Swift.String($0)) }
            if let found = names.compactMap(classNamed).first { return found }
            if names.contains("AnyObject") { return Rule.Conformance.Probe.object }
            return Rule.Conformance.argument(meeting: required)
        }

        package func classed(_ subject: Rule.Conformance.Subject) -> Swift.Bool {
            let parts = Rule.Conformance.parts(subject.name)
            return parts.indices.contains { index in
                let key = Rule.Conformance.key(parts[...index].joined(separator: "."))
                return (requirements[key] ?? []).contains { required in
                    required.split(separator: "&").map { Rule.Conformance.key(Swift.String($0)) }
                        .contains { $0 == "AnyObject" || classNamed($0) != nil }
                }
            }
        }

        private func classNamed(_ name: Swift.String) -> Swift.String? {
            if let exact = classes[name] { return exact }
            return classes.keys.sorted().first { $0.hasSuffix(".\(name)") }.flatMap { classes[$0] }
        }

        package func parameters(of subject: Rule.Conformance.Subject) -> [Swift.String]? {
            var all: [Swift.String] = []
            let parts = Rule.Conformance.parts(subject.name)
            for index in parts.indices {
                let key = Rule.Conformance.key(parts[...index].joined(separator: "."))
                guard let shape = shapes[key] else { continue }
                guard let shape else { return nil }
                all += shape
            }
            return all
        }
    }

    extension Rule.Conformance {
        static let standard: [Swift.String: Swift.Int] = [
            "Array": 1, "ArraySlice": 1, "ContiguousArray": 1, "Set": 1, "Optional": 1, "Dictionary": 2,
            "CollectionOfOne": 1, "EmptyCollection": 1, "Range": 1, "ClosedRange": 1,
        ]

        static func argument(meeting required: Swift.String) -> Swift.String {
            let names = required.split(separator: "&").map { key(Swift.String($0)) }
            if names.contains("Error") { return "Swift.Never" }
            if names.contains(where: { $0.contains("FloatingPoint") }) { return "Swift.Double" }
            return "Swift.Int"
        }

        static func parts(_ name: Swift.String) -> [Swift.String] {
            name.split(separator: ".").map { Swift.String($0).filter { !$0.isWhitespace } }
        }
    }
#endif
