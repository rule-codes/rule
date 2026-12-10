public import Rule

extension Rule.Coverage {
    public struct Function: Sendable, Hashable {
        public let target: Swift.String
        public let mangled: Swift.String
        public var name: Swift.String
        public let file: Swift.String
        public let line: Swift.Int
        public let count: Swift.Int

        public init(target: Swift.String, mangled: Swift.String, name: Swift.String? = nil, file: Swift.String, line: Swift.Int, count: Swift.Int) {
            self.target = target
            self.mangled = mangled
            self.name = name ?? mangled
            self.file = file
            self.line = line
            self.count = count
        }
    }
}
