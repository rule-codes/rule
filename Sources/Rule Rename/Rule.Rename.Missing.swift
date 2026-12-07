import Rule_Model
import SwiftParser
import SwiftSyntax

extension Rule.Rename {

    /// The `$n` of a rewrite that the use writes no argument for.
    struct Missing: Swift.Error {
        let index: Swift.Int
    }
}
