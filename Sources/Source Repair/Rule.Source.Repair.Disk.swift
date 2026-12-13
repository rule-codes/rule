extension Rule.Source.Repair {
    package struct Disk: Sendable {
        package let exists: @Sendable (Swift.String) -> Swift.Bool
        package let read: @Sendable (Swift.String) -> Result<[UInt8], Rule::Rule.Source.Reason>
        package let write: @Sendable (Swift.String, [UInt8]) -> Result<Void, Rule::Rule.Source.Reason>
        package let move: @Sendable (Swift.String, Swift.String) -> Result<Void, Rule::Rule.Source.Reason>
        package let delete: @Sendable (Swift.String) -> Result<Void, Rule::Rule.Source.Reason>

        package init(
            exists: @escaping @Sendable (Swift.String) -> Swift.Bool,
            read: @escaping @Sendable (Swift.String) -> Result<[UInt8], Rule::Rule.Source.Reason>,
            write: @escaping @Sendable (Swift.String, [UInt8]) -> Result<Void, Rule::Rule.Source.Reason>,
            move: @escaping @Sendable (Swift.String, Swift.String) -> Result<Void, Rule::Rule.Source.Reason>,
            delete: @escaping @Sendable (Swift.String) -> Result<Void, Rule::Rule.Source.Reason>
        ) {
            self.exists = exists
            self.read = read
            self.write = write
            self.move = move
            self.delete = delete
        }
    }
}
