public import JSON
public import Rule

extension Rule.Fork.Own {
    public struct Declaration: Swift.Sendable, Swift.Hashable {
        public var path: Swift.String
        public var line: Swift.Int
        public var name: Swift.String
        public var lines: Swift.Int

        public init(path: Swift.String, line: Swift.Int, name: Swift.String, lines: Swift.Int) {
            self.path = path
            self.line = line
            self.name = name
            self.lines = lines
        }
    }
}

extension Rule.Fork.Own.Declaration {
    public var message: Swift.String {
        "\(path):\(line): \(name), \(lines) \(lines == 1 ? "line" : "lines")"
    }

    public var json: JSON {
        .object([
            ("path", .string(path)),
            ("line", .number(line)),
            ("name", .string(name)),
            ("lines", .number(lines)),
        ])
    }
}
