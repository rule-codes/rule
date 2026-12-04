public import Rule_Model

extension Rule {
    /// The renames of a lower package, applied to the packages that use it.
    ///
    /// Two sources say what to rename. The compiler says where a member or a type is used under its old name:
    /// a lower package keeps each old name for one landing as a forwarder marked
    /// `@available(*, deprecated, renamed: "<new>")`, and a build of its users warns at every use, with the
    /// receiver's type already resolved, so a name that another type also has is not touched. A forwarder
    /// whose arguments change says the new use itself, `message: "rewrite: remove(from: .front)"`. A ``Map`` says
    /// what no forwarder can carry: renamed or removed products, and renamed modules. Nothing else is guessed;
    /// a place the rename cannot decide is a ``Refusal`` and stays as it is.
    public enum Rename {}
}
