extension Rule.Source.Repair {
    public struct Refusal: Sendable {
        public let reason: Rule::Rule.Source.Reason

        public init(_ reason: Rule::Rule.Source.Reason) { self.reason = reason }
    }
}

extension Rule.Source.Repair.Refusal: JSON.Coded {

    public static var coder: Coder { Coder() }
}
