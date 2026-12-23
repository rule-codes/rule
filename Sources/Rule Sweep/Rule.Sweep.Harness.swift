#if Command
    internal import Rule

    extension Rule.Sweep {
        package enum Harness {}
    }

    extension Rule.Sweep.Harness {
        package static func uses(in text: Swift.String, fleet: Swift.String) -> [Swift.String] {
            let signs = ["is deprecated", "has been renamed", "has been replaced"]
            var found: Swift.Set<Swift.String> = []
            for line in text.split(separator: "\n", omittingEmptySubsequences: true) where signs.contains(where: { line.contains($0) }) {
                var line = Swift.String(line)
                if let range = line.ranges(of: "/fleet/").last {
                    line = "\(fleet)/" + line[range.upperBound...]
                }
                found.insert(line)
            }
            return found.sorted()
        }

        package static func imports(unusedIn text: Swift.String, of name: Swift.String) -> [(file: Swift.String, line: Swift.Int)]? {
            let marker = "/fleet/\(name)/"
            var errors: Swift.Set<Swift.String> = []
            for line in text.split(separator: "\n") {
                guard let start = line.firstRange(of: marker), let error = line[start.upperBound...].firstRange(of: ": error: ")
                else { continue }
                let place = line[start.upperBound..<error.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
                guard place.count == 3, place[0].hasSuffix(".swift"), Swift.Int(place[1]) != nil, Swift.Int(place[2]) != nil else { continue }
                errors.insert(Swift.String(line[start.lowerBound...]))
            }
            guard !errors.isEmpty, errors.allSatisfy({ $0.contains("UnusedImportAccess") }) else { return nil }
            return errors.sorted().compactMap { error in
                let place = error.dropFirst(marker.count).split(separator: ":", omittingEmptySubsequences: false)
                guard let line = Swift.Int(place[1]) else { return nil }
                return ("\(name)/\(place[0])", line)
            }
        }

        package static func lowered(_ source: Swift.String, line: Swift.Int) -> Swift.String {
            var lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
            guard line >= 1, line <= lines.count else { return source }
            let text = lines[line - 1]
            let indent = text.prefix { $0 == " " || $0 == "\t" }
            guard text.dropFirst(indent.count).hasPrefix("public import ") else { return source }
            lines[line - 1] = Swift.String(indent) + Swift.String(text.dropFirst(indent.count + "public ".count))
            return lines.joined(separator: "\n")
        }

        package static func interface(exitedCleanly: Swift.Bool, output: Swift.String) -> Swift.String {
            if exitedCleanly { return "same" }
            let lines = output.split(separator: "\n")
            if output.contains("breaking change") {
                let breakage = lines.first { $0.contains("API breakage:") }.map { line in
                    line[(line.ranges(of: "API breakage: ").last?.upperBound ?? line.startIndex)...]
                }
                return "changed: \((breakage ?? "").prefix(200))"
            }
            return "not compared: \((lines.first { $0.contains("error:") } ?? "").prefix(200))"
        }
    }
#endif
