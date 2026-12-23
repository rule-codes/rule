#if Command
    import Product_Macro

    extension Rule.Source.Repair {
        @Memberwise
        package struct Disk: Sendable {
            package let exists: @Sendable (Swift.String) -> Swift.Bool
            package let read: @Sendable (Swift.String) -> Result<[UInt8], Rule::Rule.Source.Reason>
            package let write: @Sendable (Swift.String, [UInt8]) -> Result<Void, Rule::Rule.Source.Reason>
            package let move: @Sendable (Swift.String, Swift.String) -> Result<Void, Rule::Rule.Source.Reason>
            package let delete: @Sendable (Swift.String) -> Result<Void, Rule::Rule.Source.Reason>
        }
    }
#endif
