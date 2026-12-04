public import Rule_Model

extension Rule.Composition {
    /// Which traits of its members the root package turns on. One graph has one set of traits for each package, so
    /// a trait that one member needs is on for every member that uses the same package.
    public enum Traits: Swift.Sendable {
        /// Every trait a member declares: a test of a target behind a trait compiles only with that trait on.
        case declared
        /// The default traits only, as `swift test` in the member's own checkout has them.
        case defaults
    }

    /// How a member's use of a deprecated name is reported.
    public enum Deprecations: Swift.Sendable {
        /// As the member's own settings say: an error in a member that treats warnings as errors, so its module
        /// does not compile and the build stops there.
        case stated
        /// A warning in every member. One build then reports every use, which `rule codes rename` reads.
        case warnings
    }
}
