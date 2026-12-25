#if Command
    internal import Git
    package import JSON
    package import Rule

    extension Rule.Coverage {
        package struct Export: Sendable {
            package let documents: [JSON]

            package init(_ json: JSON) {
                self.documents = [json]
            }

            package init(_ documents: [JSON]) {
                self.documents = documents
            }
        }
    }

    extension Rule.Coverage.Export {
        package typealias Library = (target: Swift.String, directory: Swift.String)

        static func place(of text: Swift.String, root: Swift.String, libraries: [Library]) -> (target: Swift.String, file: Git::Git.Path)? {
            for library in libraries {
                let prefix = library.directory.hasSuffix("/") ? library.directory : library.directory + "/"
                guard text.hasPrefix(prefix) else { continue }
                let rootPrefix = root.hasSuffix("/") ? root : root + "/"
                return Git::Git.Path(rawValue: text.hasPrefix(rootPrefix) ? Swift.String(text.dropFirst(rootPrefix.count)) : text).map { (library.target, $0) }
            }
            return nil
        }

        static func mangled(_ function: JSON) -> Swift.String {
            let written = Swift.String(function["name"])
            return written.firstRange(of: "$s").map { Swift.String(written[$0.lowerBound...]) } ?? written
        }

        package func functions(root: Swift.String, libraries: [Library]) -> [Rule.Coverage.Function] {
            var found: [Swift.String: Rule.Coverage.Function] = [:]
            for data in documents.flatMap({ $0["data"].array ?? [] }) {
                for function in data["functions"].array ?? [] {
                    guard let file = (function["filenames"].array ?? []).first.map({ Swift.String($0) }),
                        let place = Self.place(of: file, root: root, libraries: libraries)
                    else { continue }
                    let mangled = Self.mangled(function)
                    let line = Swift.Int(function["regions"][0][0]) ?? 0
                    let column = Swift.Int(function["regions"][0][1]) ?? 0
                    let count = Swift.Int(function["count"]) ?? 0
                    if let earlier = found[mangled], earlier.count >= count { continue }
                    found[mangled] = .init(target: place.target, mangled: mangled, file: place.file, line: line, column: column, count: count)
                }
            }
            let destroying = Swift.Set(found.keys.filter { $0.hasSuffix("fd") })
            found = found.filter { !($0.key.hasSuffix("fD") && destroying.contains($0.key.dropLast() + "d")) }
            return found.values.sorted { ($0.file, $0.line, $0.mangled) < ($1.file, $1.line, $1.mangled) }
        }

        package func regions(root: Swift.String, libraries: [Library], excepting: Swift.Set<Swift.String> = []) -> [Rule.Coverage.Region] {
            var counts: [Rule.Coverage.Region: Swift.Int] = [:]
            for data in documents.flatMap({ $0["data"].array ?? [] }) {
                for function in data["functions"].array ?? [] {
                    guard !excepting.contains(Self.mangled(function)) else { continue }
                    let files = (function["filenames"].array ?? []).map { Self.place(of: Swift.String($0), root: root, libraries: libraries)?.file }
                    for region in function["regions"].array ?? [] {
                        let values = (region.array ?? []).map { Swift.Int($0) ?? 0 }
                        guard values.count >= 8, values[7] == 0, files.indices.contains(values[5]), let file = files[values[5]],
                            !Rule.Coverage.Function.generated(file)
                        else { continue }
                        let read = Rule.Coverage.Region(
                            file: file,
                            start: .init(line: values[0], column: values[1]),
                            end: .init(line: values[2], column: values[3]),
                            count: 0
                        )
                        counts[read] = Swift.max(counts[read] ?? 0, values[4])
                    }
                }
            }
            return counts.map { .init(file: $0.key.file, start: $0.key.start, end: $0.key.end, count: $0.value) }
                .sorted { ($0.file, $0.start, $1.end) < ($1.file, $1.start, $0.end) }
        }

        package func lines(root: Swift.String, libraries: [Library]) -> [Swift.String: (count: Swift.Int, covered: Swift.Int)] {
            var files: [Git::Git.Path: File] = [:]
            for data in documents.flatMap({ $0["data"].array ?? [] }) {
                for file in data["files"].array ?? [] {
                    guard let place = Self.place(of: Swift.String(file["filename"]), root: root, libraries: libraries),
                        !Rule.Coverage.Function.generated(place.file)
                    else { continue }
                    let summary = file["summary"]["lines"]
                    let read = File(
                        target: place.target,
                        count: Swift.Int(summary["count"]) ?? 0,
                        covered: Swift.Int(summary["covered"]) ?? 0,
                        executed: documents.count > 1 ? Self.executed(file["segments"].array ?? []) : []
                    )
                    files[place.file] = files[place.file].map { $0.merged(read) } ?? read
                }
            }
            var lines: [Swift.String: (count: Swift.Int, covered: Swift.Int)] = [:]
            for file in files.values {
                var total = lines[file.target] ?? (0, 0)
                total.count += file.count
                total.covered += file.covered
                lines[file.target] = total
            }
            return lines
        }

        static func executed(_ segments: [JSON]) -> Swift.Set<Swift.Int> {
            typealias Segment = (line: Swift.Int, count: Swift.Int, counted: Swift.Bool, entry: Swift.Bool, gap: Swift.Bool)
            let read: [Segment] = segments.map { segment in
                (
                    Swift.Int(segment[0]) ?? 0, Swift.Int(segment[2]) ?? 0, Swift.Bool(segment[3]) ?? false,
                    Swift.Bool(segment[4]) ?? false, Swift.Bool(segment[5]) ?? false
                )
            }
            guard let first = read.first?.line, let last = read.last?.line, first <= last else { return [] }
            var lines: Swift.Set<Swift.Int> = []
            var wrapped: Segment?
            var index = 0
            for line in first...last {
                var own: [Segment] = []
                while index < read.count, read[index].line == line {
                    own.append(read[index])
                    index += 1
                }
                let starts = own.filter { $0.entry && $0.counted && !$0.gap }
                let skipped = own.first.map { !$0.counted && $0.entry } ?? false
                if !skipped {
                    var count = (wrapped?.counted ?? false) ? (wrapped?.count ?? 0) : 0
                    for start in starts { count = Swift.max(count, start.count) }
                    if count > 0 { lines.insert(line) }
                }
                if let end = own.last { wrapped = end }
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
#endif
