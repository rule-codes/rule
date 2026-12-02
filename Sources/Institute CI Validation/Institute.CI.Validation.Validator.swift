import GitHub_Standard
public import Institute_CI_Model
public import Institute_Model

import struct Swift.String

extension Institute.CI.Validation {
    /// One rule implementation.
    ///
    /// The whole contract, and nothing more:
    ///
    /// - `rules` — the identifiers this validator is authoritative for.
    ///   A validator may cover more than one, and the fixture corpus
    ///   indexes by rule, not by validator.
    /// - `findings(in:)` — a pure question. It returns; it does not
    ///   print, exit, or read process state. That is what makes the
    ///   fixture harness and in-process tests both possible against the same code.
    /// - `throws(EnvironmentDefect)` — the only failure a validator may
    ///   raise. A rule violation is a return value; an unanswerable
    ///   question is the throw. Typed throws makes the two
    ///   non-interchangeable at compile time rather than by convention.
    ///
    /// Findings are returned in the order the validator discovered them.
    /// Callers that compare implementations sort first; see
    /// `Finding.tsv`.
    /// A validator is a *value*, not a type the registry reflects over.
    /// It is stateless and `Sendable`, so one instance answers for the
    /// whole process and the registry is a plain array.
    public protocol Validator: Sendable {
        /// The rule identifiers this validator answers for.
        var rules: [Rule] { get }

        /// Every violation this validator finds in the subject.
        func findings(in subject: Subject) throws(EnvironmentDefect) -> [Finding]
    }
}
