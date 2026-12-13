package import JSON
package import Rule

extension Rule.Coverage {
    package struct Export: Sendable {
        package let json: JSON

        package init(_ json: JSON) {
            self.json = json
        }
    }
}

extension Rule.Coverage.Export {
    package typealias Library = (target: Swift.String, directory: Swift.String)

    static func place(of file: Swift.String, root: Swift.String, libraries: [Library]) -> (target: Swift.String, file: Swift.String)? {
        for library in libraries {
            let prefix = library.directory.hasSuffix("/") ? library.directory : library.directory + "/"
            guard file.hasPrefix(prefix) else { continue }
            let rootPrefix = root.hasSuffix("/") ? root : root + "/"
            return (library.target, file.hasPrefix(rootPrefix) ? Swift.String(file.dropFirst(rootPrefix.count)) : file)
        }
        return nil
    }

    package func functions(root: Swift.String, libraries: [Library]) -> [Rule.Coverage.Function] {
        var found: [Swift.String: Rule.Coverage.Function] = [:]
        for data in json["data"].array ?? [] {
            for function in data["functions"].array ?? [] {
                guard let file = (function["filenames"].array ?? []).first.map({ Swift.String($0) }),
                    let place = Self.place(of: file, root: root, libraries: libraries)
                else { continue }
                let written = Swift.String(function["name"])
                let mangled = written.firstRange(of: "$s").map { Swift.String(written[$0.lowerBound...]) } ?? written
                let line = Swift.Int(function["regions"][0][0]) ?? 0
                let count = Swift.Int(function["count"]) ?? 0
                if let earlier = found[mangled], earlier.count >= count { continue }
                found[mangled] = .init(target: place.target, mangled: mangled, file: place.file, line: line, count: count)
            }
        }
        return found.values.sorted { ($0.file, $0.line, $0.mangled) < ($1.file, $1.line, $1.mangled) }
    }

    package func lines(root: Swift.String, libraries: [Library]) -> [Swift.String: (count: Swift.Int, covered: Swift.Int)] {
        var lines: [Swift.String: (count: Swift.Int, covered: Swift.Int)] = [:]
        for data in json["data"].array ?? [] {
            for file in data["files"].array ?? [] {
                guard let place = Self.place(of: Swift.String(file["filename"]), root: root, libraries: libraries) else { continue }
                let summary = file["summary"]["lines"]
                var total = lines[place.target] ?? (0, 0)
                total.count += Swift.Int(summary["count"]) ?? 0
                total.covered += Swift.Int(summary["covered"]) ?? 0
                lines[place.target] = total
            }
        }
        return lines
    }

    package static func demangled(_ output: Swift.String) -> [Swift.String: Swift.String] {
        var names: [Swift.String: Swift.String] = [:]
        for line in output.split(separator: "\n") {
            guard let arrow = line.firstRange(of: " ---> ") else { continue }
            names[Swift.String(line[..<arrow.lowerBound])] = Swift.String(line[arrow.upperBound...])
        }
        return names
    }
}
