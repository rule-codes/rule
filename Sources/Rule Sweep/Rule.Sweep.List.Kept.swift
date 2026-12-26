#if Command
    package import JSON
    package import Rule

    extension Rule.Sweep.List {
        package struct Kept: Swift.Sendable {
            package private(set) var lines: [Line]

            package init(_ lines: [Line] = []) {
                self.lines = lines
            }
        }
    }

    extension Rule.Sweep.List.Kept {
        static let most = 6

        package init(lines: [JSON]) throws(Rule.Error) {
            var read: [Line] = []
            do throws(JSON.Error) {
                for line in lines { read.append(try Line(json: line)) }
            } catch {
                throw .configuration("a kept result of a list cannot be read: \(error)")
            }
            self.init(read)
        }

        package var text: Swift.String { lines.map { $0.json.serialize() + "\n" }.joined() }

        package func line(_ key: Swift.String, of repository: Rule.Repository.Slug) -> Line? {
            lines.last { $0.key == key && $0.repository == repository }
        }

        package mutating func keep(_ new: [Line]) {
            for line in new {
                lines.removeAll { $0.key == line.key && $0.repository == line.repository }
                lines.append(line)
            }
            var counts: [Rule.Repository.Slug: Swift.Int] = [:]
            var recent: [Line] = []
            for line in lines.reversed() where counts[line.repository, default: 0] < Self.most {
                counts[line.repository, default: 0] += 1
                recent.append(line)
            }
            lines = recent.reversed()
        }
    }
#endif
