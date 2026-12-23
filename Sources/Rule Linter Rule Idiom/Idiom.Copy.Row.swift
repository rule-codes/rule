internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Idiom.Copy {

    struct Row {
        let first: AbsolutePosition
        let count: Swift::Int
        let origin: Origin
    }
}

extension Idiom.Copy.Row {
    var message: Swift::String {
        switch origin {
        case .parameter:
            "[field copies]: \(count) parameters in a row are stored under their own names. `@Memberwise` (rule-codes/product, trait Macro) writes "
                + "this initializer. It cannot yet write one where a `let` has a default in the initializer; that one stays."

        case .value(let base):
            "[field copies]: \(count) fields in a row are copied by name from `\(base)` in a file with the row of a table. `@Mapped` "
                + "(rule-codes/sql) writes the conversion both ways, with `@Convert` on a column of another type. It cannot yet write a row "
                + "with a column that the value lacks; that one stays."
        }
    }
}
