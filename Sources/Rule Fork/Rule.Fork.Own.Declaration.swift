package import JSON
internal import Rule

extension Rule.Fork.Own {
    package struct Declaration: Swift.Sendable, Swift.Hashable {
        package var path: Swift.String
        package var line: Swift.Int
        package var name: Swift.String
        package var lines: Swift.Int

        package init(path: Swift.String, line: Swift.Int, name: Swift.String, lines: Swift.Int) {
            self.path = path
            self.line = line
            self.name = name
            self.lines = lines
        }
    }
}

extension Rule.Fork.Own.Declaration {
    package var message: Swift.String {
        "\(path):\(line): \(name), \(lines) \(lines == 1 ? "line" : "lines")"
    }

    package var json: JSON {
        .object([
            ("path", .string(path)),
            ("line", .number(line)),
            ("name", .string(name)),
            ("lines", .number(lines)),
        ])
    }
}
