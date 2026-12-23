#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `suite per file` = Lint.Rule(
            .`suite per file`,
            default: .note,
            repair: { source in testingSuitePerFileRepair(source) }
        ) { source in
            guard let test = Manifest.Test(source) else { return [] }
            let outline = `Testing Outline`(of: source.tree)
            guard !outline.isEmpty, !outline.keepsForm(named: test.stem) else { return [] }
            var sites = outline.suites.filter { !($0.top && $0.name == test.stem) }.map { suite in
                Lint.Rule.Site(
                    at: suite.position,
                    case: suite.top ? "named otherwise" : "nested",
                    ["stem": test.stem, "suite": suite.names.joined(separator: ".")]
                )
            }
            if let loose = outline.loose.first {
                sites.append(Lint.Rule.Site(at: loose, case: "no suite", ["stem": test.stem]))
            }
            return sites
        }
    }
#endif
