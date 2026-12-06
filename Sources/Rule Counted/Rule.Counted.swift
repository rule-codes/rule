public import Rule_Model

extension Rule {
    /// A package's counted allocation suite, written from its public calls.
    ///
    /// The suite has the shape of the pilots (rule-codes/fips-180-4#1): it is compiled in release builds only, and
    /// each test counts the allocation calls of one public call after a warm-up call, past those of an empty body.
    /// A call is written when every value it needs comes from a literal, a case without payload, a static
    /// property, or a public initializer whose arguments do. Each value is a `static let` with its type written
    /// out, so the counted closure holds the call alone. A call is expected to make no allocation, or at most one when
    /// it returns a string, array, set or dictionary, or a new instance of a class: the result the caller asked for.
    /// What cannot be written that way is a ``Refusal``; the compiler and the test run decide the rest.
    public enum Counted {}
}
