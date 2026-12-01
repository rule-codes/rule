public import Institute_Model

extension Institute.Composition {
    /// Which traits of its members the root package turns on. One graph has one set of traits for each package, so
    /// a trait that one member needs is on for every member that uses the same package.
    public enum Traits: Swift.Sendable {
        /// Every trait a member declares: a test of a target behind a trait compiles only with that trait on.
        case declared
        /// The default traits only, as `swift test` in the member's own checkout has them.
        case defaults
    }
}
