extension Rule {
    /// The Rule Application: the composition that operates an Rule
    /// checkout, as distinct from the Institute domain model it composes.
    ///
    /// Domain semantics — inventory, dependency, doctor, lint, instruments,
    /// conversion, development — are owned by `Rule` itself. This
    /// namespace owns only the act of operating them: the command surface and
    /// the wiring that binds it to a root.
    public enum Application {}
}
