#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `area direction` = Lint.Rule(.`area direction`) { source in
            guard !Lint.Rule.Scope.File.isManifest(source.path), let place = ProductPlace(source), !place.test,
                let file = `Area Direction`(source)
            else { return nil }
            let later = Swift::Set(file.areas.dropFirst(file.index + 1))
            return `Area Direction`.Visitor.found(in: source.tree, root: file.root, later: later).map { reference in
                Lint.Rule.Site(
                    at: reference.position,
                    here: "This file is of `\(file.root).\(file.areas[file.index])`, which comes before "
                        + "`\(file.root).\(reference.area)`; move the code into the later area, or what both need into an earlier "
                        + "one or the core."
                )
            }
        }
    }
#endif
