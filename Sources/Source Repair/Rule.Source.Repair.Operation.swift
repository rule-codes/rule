extension Rule.Source.Repair {
    public struct Operation: Hashable, Sendable {
        public let edit: Lint.Rule.Repair.Edit<Swift.String, [UInt8]>
        public let expected: Swift.String?

        private init(edit: Lint.Rule.Repair.Edit<Swift.String, [UInt8]>, expected: Swift.String?) {
            self.edit = edit
            self.expected = expected
        }
    }
}

extension Rule.Source.Repair.Operation {
    public static func rewrite(path: Swift.String, expected: Swift.String, replacement: [UInt8]) -> Self {
        .init(edit: .rewrite(path: path, contents: replacement), expected: expected)
    }

    public static func create(path: Swift.String, contents: [UInt8]) -> Self {
        .init(edit: .create(path: path, contents: contents), expected: nil)
    }

    public static func move(from: Swift.String, to: Swift.String, expected: Swift.String) -> Self {
        .init(edit: .move(from: from, to: to), expected: expected)
    }

    public static func delete(path: Swift.String, expected: Swift.String) -> Self {
        .init(edit: .delete(path: path), expected: expected)
    }
}
